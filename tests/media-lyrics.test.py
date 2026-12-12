import base64
import importlib.util
import json
import os
import sqlite3
import tempfile
import unittest
from contextlib import closing
from pathlib import Path
from unittest.mock import patch

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/media_lyrics.py"
spec = importlib.util.spec_from_file_location("media_lyrics", SCRIPT)
lyrics = importlib.util.module_from_spec(spec)
spec.loader.exec_module(lyrics)


class LyricsTests(unittest.TestCase):
    title = "rebellion -たいせつなもののために-"
    track = (title, "3L", "騙 (配信ver)", 379)

    def test_group_credit_is_a_fallback(self):
        fallback = lyrics.score_match(*self.track, self.title, "凋叶棕", "騙 (配信Ver)", 378)
        self.assertGreaterEqual(fallback, 0)
        for artist in ("3L", "3L / Guest"):
            self.assertGreater(lyrics.score_match(*self.track, self.title, artist, "", 0),
                               fallback)

    def test_reject_unrelated_recordings(self):
        for title, album, duration in (
            (self.title, "rebellion", 381),
            (self.title, "", 379),
            (self.title, self.track[2], None),
            (self.title, self.track[2], 376),
            (self.title + " (Live)", self.track[2], 379),
        ):
            with self.subTest(title=title, album=album, duration=duration):
                self.assertLess(lyrics.score_match(*self.track, title, "Other", album, duration), 0)
        self.assertLess(lyrics.score_match("Song", "First", "Song", 180,
                                           "Song", "Second", "Song", 180), 0)
        self.assertLess(lyrics.score_match(*self.track, *self.track[:3], 400), 0)

    def test_group_release_reaches_lyric_search(self):
        songs = [
            dict(songname=self.title, singername="Other", album_name="rebellion",
                 duration=381, hash="wrong"),
            dict(songname=self.title, singername="凋叶棕", album_name="騙 (配信Ver)",
                 duration=378, hash="right"),
        ]
        responses = [
            {"data": {"info": songs}},
            {"candidates": [dict(id="1", accesskey="test", singer="3L")]},
            {"content": base64.b64encode(b"[00:37.899]test").decode()},
        ]
        with patch.object(lyrics, "request_json", side_effect=responses) as request:
            self.assertEqual(lyrics.fetch_kugou(*self.track), [(37899, "test")])
            self.assertEqual(request.call_args_list[1].kwargs["hash"], "right")


class SPlayerTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        env = patch.dict(os.environ, XDG_CONFIG_HOME=tmp.name)
        env.start()
        self.addCleanup(env.stop)
        self.db = Path(tmp.name) / "SPlayer-Next/app-data/database/library.db"
        self.db.parent.mkdir(parents=True)

    def test_synced_formats(self):
        for fmt, content in (
            ("lrc", "[00:01.234]One two"),
            ("yrc", "[1234,500](1234,300,0)One (1534,200,0)two"),
            ("krc", "[00:01.234]<0,300>One <300,200>two"),
            ("qrc", '<Lyric LyricContent="[1234,500]One (1234,300)two(1534,200)"/>'),
        ):
            with self.subTest(fmt=fmt):
                self.assertEqual(lyrics.parse_splayer_lyrics(fmt, content), [(1234, "One two")])

    def test_unavailable_cache(self):
        self.assertEqual(lyrics.splayer_lyrics(*LyricsTests.track), [])
        self.assertFalse(self.db.exists())
        self.db.write_bytes(b"invalid")
        self.assertEqual(lyrics.splayer_lyrics(*LyricsTests.track), [])

    def test_read_only_track_match(self):
        track = dict(title="Song", artists=[dict(name="Vocal")],
                     album=dict(name="Release"), duration=180500)
        with closing(sqlite3.connect(self.db)) as db:
            db.executescript("""
                CREATE TABLE play_history(source, track_id, started_at, track_json);
                CREATE TABLE lyric_cache(platform, platform_id, data);
                INSERT INTO lyric_cache VALUES ('other', '123', '{}');
            """)
            db.execute("INSERT INTO play_history VALUES ('test', '123', 1, ?)",
                       (json.dumps(track),))
            db.execute("INSERT INTO lyric_cache VALUES ('test', '123', ?)",
                       (json.dumps(dict(format="lrc", content="[00:01]test")),))
            db.commit()
        original = self.db.read_bytes()
        self.assertEqual(lyrics.splayer_lyrics("Song", "Vocal", "Release", 181), [(1000, "test")])
        self.assertEqual(lyrics.splayer_lyrics("Song", "Other", "Release", 181), [])
        self.assertEqual(lyrics.splayer_lyrics("Song", "Vocal", "Live", 181), [])
        self.assertEqual(lyrics.splayer_lyrics("Song", "Vocal", "Release", 200), [])
        self.assertEqual(self.db.read_bytes(), original)


if __name__ == "__main__":
    unittest.main()
