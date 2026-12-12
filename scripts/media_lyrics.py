#!/usr/bin/env python3

import base64
import binascii
import hashlib
import html
import json
import os
import re
import sqlite3
import sys
import tempfile
import zlib
from contextlib import closing
from http.client import HTTPException
from pathlib import Path
from urllib.parse import urlencode
from urllib.request import Request, urlopen


LRCLIB = "https://lrclib.net/api"
KUGOU_SONGS = "http://msearchcdn.kugou.com/api/v3/search/song"
KUGOU_LYRICS = "http://krcs.kugou.com"
# Public KRC format, as used by Nyxuri's shell/scripts/media/kugou_lyrics.py.
KRC_KEY = b"@Gaw^2tGQ61-\xce\xd2ni"
LRC_STAMP = r"\[(\d+):(\d{1,2})(?:[.:](\d{1,3}))?\]"
LRC_LINE = re.compile(rf"^(?P<stamps>(?:{LRC_STAMP})+)(?P<lyric>.*)$")
KRC_LINE = re.compile(r"^\[(\d+),\d+\](.*)$")
KRC_WORD = re.compile(r"<-?\d+,-?\d+,-?\d+>")
SPLAYER_WORD = re.compile(r"\(-?\d+,\d+(?:,\d+)?\)|<-?\d+,\d+(?:,\d+)?>")


def request_json(url, **params):
    request = Request(
        f"{url}?{urlencode(params)}",
        headers={"User-Agent": "Mozilla/5.0 (X11; Linux x86_64) lc_qs_niri"},
    )
    try:
        with urlopen(request, timeout=2.5) as response:
            return json.load(response)
    except (HTTPException, OSError, ValueError):
        return None


def parse_lyrics(text):
    lines = {}
    offset_tag = re.search(r"^\[offset:\s*([+-]?\d+)\s*\]", text, re.M | re.I)
    offset = int(offset_tag[1]) if offset_tag else 0
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if krc := KRC_LINE.match(line):
            lyric = KRC_WORD.sub("", krc[2]).strip()
            if lyric:
                lines[int(krc[1])] = lyric
        elif lrc := LRC_LINE.match(line):
            lyric = lrc["lyric"].strip()
            if lyric:
                for minutes, seconds, fraction in re.findall(LRC_STAMP, lrc["stamps"]):
                    start = (int(minutes) * 60 + int(seconds)) * 1000
                    start += int(fraction.ljust(3, "0"))
                    lines[max(0, start - offset)] = lyric
    return sorted(lines.items())


def decode_krc(content):
    try:
        data = base64.b64decode(content)
        if data.startswith(b"krc1"):
            payload = bytes(
                byte ^ KRC_KEY[index % len(KRC_KEY)]
                for index, byte in enumerate(data[4:])
            )
            data = zlib.decompress(payload)
        return data.decode("utf-8-sig")
    except (binascii.Error, UnicodeError, ValueError, zlib.error):
        return ""


def normalized_name(value):
    value = re.sub(r"\s*[\[(](?:feat\.|remastered\b)[^\])]*[\])]",
                   "", str(value or ""), flags=re.I)
    return "".join(character for character in value.casefold() if character.isalnum())


def parse_splayer_lyrics(fmt, content):
    if fmt == "qrc":
        # QRC stores the lines inside an XML attribute. Preserve line breaks.
        match = re.search(r'LyricContent="([^"]*)"', content)
        if match:
            content = html.unescape(match[1])
    if fmt in ("yrc", "qrc", "krc"):
        content = SPLAYER_WORD.sub("", content)
    return parse_lyrics(content)


def splayer_lyrics(title, artist, album, duration):
    config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    library = config / "SPlayer-Next/app-data/database/library.db"
    wanted_artist = normalized_name(artist)
    if not library.is_file() or not wanted_artist or not duration:
        return []

    # The MPRIS track ID is a timestamp. Resolve the platform ID locally
    # using only matching track records, without modifying SPlayer's cache.
    query = """
        SELECT h.track_json, c.data
        FROM play_history AS h
        JOIN lyric_cache AS c ON c.platform = h.source AND c.platform_id = h.track_id
        WHERE json_valid(h.track_json)
            AND json_extract(h.track_json, '$.title') = ?
            AND abs(json_extract(h.track_json, '$.duration') - ?) <= 2000
        ORDER BY h.started_at DESC LIMIT 8
    """
    try:
        uri = library.as_uri() + "?mode=ro"
        with closing(sqlite3.connect(uri, uri=True, timeout=0.15)) as db:
            rows = db.execute(query, (title, duration * 1000)).fetchall()
    except (sqlite3.Error, ValueError):
        return []

    for metadata, cached in rows:
        try:
            track = json.loads(metadata)
            artists = [entry["name"] for entry in track["artists"]]
            if not artists or wanted_artist not in (
                    normalized_name("".join(artists)), normalized_name(artists[0])):
                continue
            if album and normalized_name(album) != normalized_name(track["album"]["name"]):
                continue
            data = json.loads(cached)
            lines = parse_splayer_lyrics(data["format"], data["content"])
            if lines:
                return lines
        except (ValueError, TypeError, IndexError, KeyError, AttributeError):
            continue
    return []


def score_match(title, artist, album, duration, match_title, match_artist,
                match_album, match_duration):
    if normalized_name(title) != normalized_name(match_title):
        return -1

    wanted_artist = normalized_name(artist)
    found_artist = normalized_name(match_artist)
    wanted_album = normalized_name(album)
    same_album = bool(wanted_album) and wanted_album == normalized_name(match_album)
    try:
        match_duration = float(match_duration or 0)
    except (ValueError, TypeError):
        match_duration = 0
    difference = (abs(duration - match_duration)
                  if duration > 0 and match_duration > 0 else None)
    if difference is not None and difference > 10:
        return -1

    if wanted_artist and found_artist:
        if wanted_artist == found_artist:
            score = 6
        elif wanted_artist in found_artist or found_artist in wanted_artist:
            score = 3
        elif (same_album and wanted_album != normalized_name(title)
              and difference is not None and difference <= 2):
            # A release may credit the group instead of the vocalist. Keep
            # this below artist matches even with the album and timing bonus.
            return 1
        else:
            return -1
    else:
        score = 0

    if same_album:
        score += 2
    if difference is not None:
        score += 3 if difference <= 2 else 1
    return score


def fetch_kugou(title, artist, album, duration):
    data = request_json(KUGOU_SONGS, keyword=f"{title} {artist}".strip(),
                        page=1, pagesize=5)
    if not isinstance(data, dict):
        return []
    songs = (data.get("data") or {}).get("info") or []
    ranked = sorted(
        ((score_match(title, artist, album, duration, song.get("songname"),
                      song.get("singername"), song.get("album_name"),
                      song.get("duration")), song["hash"])
         for song in songs if song.get("hash")),
        key=lambda candidate: candidate[0],
        reverse=True,
    )
    for score, song_hash in ranked[:2]:
        if score < 0:
            break
        search = request_json(f"{KUGOU_LYRICS}/search", ver=1, man="yes",
                              client="mobi", keyword="", duration=0, hash=song_hash)
        candidates = (search.get("candidates") or []) if isinstance(search, dict) else []
        for candidate in candidates[:2]:
            if not candidate.get("id") or not candidate.get("accesskey"):
                continue
            result = request_json(
                f"{KUGOU_LYRICS}/download", ver=1, client="mobi",
                id=candidate["id"], accesskey=candidate["accesskey"],
                fmt=candidate.get("fmt") or "krc", charset="utf8",
            )
            if isinstance(result, dict) and isinstance(result.get("content"), str):
                lines = parse_lyrics(decode_krc(result["content"]))
                if lines:
                    return lines
    return []


def fetch_lrclib(title, artist, album, duration):
    query = {"track_name": title, "artist_name": artist}
    if album and artist and duration > 0:
        result = request_json(f"{LRCLIB}/get", **query, album_name=album,
                              duration=duration)
        if isinstance(result, dict) and result.get("syncedLyrics"):
            lines = parse_lyrics(result["syncedLyrics"])
            if lines:
                return lines

    results = request_json(f"{LRCLIB}/search", **query)
    if not isinstance(results, list):
        return []
    best_score = -1
    best_lines = []
    for result in results:
        if not result.get("syncedLyrics"):
            continue
        score = score_match(title, artist, album, duration, result.get("trackName"),
                            result.get("artistName"), result.get("albumName"),
                            result.get("duration"))
        if score > best_score:
            lines = parse_lyrics(result["syncedLyrics"])
            if lines:
                best_score, best_lines = score, lines
    return best_lines


def load_lyrics(title, artist, album, duration):
    cache_home = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
    cache_dir = cache_home / "quickshell" / "lc_qs_niri" / "lyrics"
    key = json.dumps([title, artist, album, duration], ensure_ascii=False)
    path = cache_dir / (hashlib.sha256(key.encode()).hexdigest() + ".json")
    try:
        with path.open(encoding="utf-8") as cached:
            lines = json.load(cached)
        if isinstance(lines, list) and lines:
            return lines
    except (OSError, ValueError):
        pass

    lines = fetch_kugou(title, artist, album, duration)
    if not lines:
        lines = fetch_lrclib(title, artist, album, duration)
    if lines:
        try:
            cache_dir.mkdir(parents=True, exist_ok=True)
            with tempfile.TemporaryDirectory(dir=cache_dir) as temporary:
                output = Path(temporary) / "lyrics.json"
                output.write_text(json.dumps(lines, ensure_ascii=False),
                                  encoding="utf-8")
                output.replace(path)
        except OSError:
            pass
    return lines


if __name__ == "__main__":
    _, title, artist, album, duration, *options = sys.argv
    track = title, artist, album, int(duration)
    local = splayer_lyrics(*track) if "--splayer" in options else []
    print(json.dumps(local or load_lyrics(*track), ensure_ascii=False))
