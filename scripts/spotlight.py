"""Local file search and conversion helpers for Spotlight."""
import json
import mimetypes
import os
from datetime import datetime, timezone
from decimal import Decimal, localcontext
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
from urllib.request import urlopen
from zoneinfo import ZoneInfo


def search(query, directory):
    fd = shutil.which("fd") or shutil.which("fdfind")
    if not fd:
        return {"error": "fd"}
    directory = Path(directory).expanduser() if directory else Path.home()
    if not directory.is_dir():
        return {"rows": []}
    args = [fd, "--fixed-strings", "--ignore-case", "--color", "never",
            "--type", "file", "--type", "directory", "--absolute-path",
            "--print0", "--max-results", "51", "--threads", "2"]
    if "/" in query:
        args.append("--full-path")
    if not query:
        args.extend(["--max-depth", "1"])
    try:
        output = subprocess.run(args + ["--", query, str(directory)],
                                capture_output=True, timeout=3, check=True).stdout
        limited = False
    except subprocess.TimeoutExpired as error:
        output = error.stdout or b""
        limited = True
    paths = [Path(os.fsdecode(path)) for path in output.split(b"\0")[:-1]]
    def order(path):
        name, needle = path.name.casefold(), query.casefold()
        return name != needle, not name.startswith(needle), len(path.parts), name
    rows = [{"name": path.name, "path": str(path), "directory": path.is_dir()}
            for path in sorted(paths, key=order)[:50]]
    return {"rows": rows, "limited": limited or len(paths) > 50}


def open_path(path, reveal):
    target = Path(path)
    if not target.exists():
        raise ValueError("missing")
    uri = target.as_uri()
    if reveal:
        try:
            subprocess.run(["gdbus", "call", "--session", "--dest",
                            "org.freedesktop.FileManager1", "--object-path",
                            "/org/freedesktop/FileManager1", "--method",
                            "org.freedesktop.FileManager1.ShowItems",
                            json.dumps([uri]), ""], capture_output=True,
                           check=True, timeout=2)
            return {}
        except (OSError, subprocess.SubprocessError):
            uri = target.parent.as_uri()
    elif not target.is_dir():
        mime = mimetypes.guess_type(target)[0]
        if (os.access(target, os.X_OK) or target.suffix.lower() in {
                ".desktop", ".sh", ".appimage", ".run", ".exe", ".bat", ".msi"}
                or mime in {"application/x-desktop", "application/x-executable"}):
            raise ValueError("executable")
    subprocess.run(["gio", "open", uri], capture_output=True, check=True, timeout=4)
    return {}


def convert_time(query):
    source, sep, destination = query.strip().partition(" to ")
    if not sep:
        raise ValueError("format")
    destination = ZoneInfo(destination.strip())
    if source.lower() == "now":
        instants = [datetime.now().astimezone()]
    else:
        date, zone = source.rsplit(maxsplit=1)
        naive = datetime.fromisoformat(date)
        if naive.tzinfo is not None:
            raise ValueError("format")
        origin = ZoneInfo(zone)
        instants = []
        for fold in (0, 1):
            candidate = naive.replace(tzinfo=origin, fold=fold)
            utc = candidate.astimezone(timezone.utc)
            if (utc.astimezone(origin).replace(tzinfo=None) == naive
                    and all(utc != previous.astimezone(timezone.utc) for previous in instants)):
                instants.append(candidate)
        if not instants:
            raise ValueError("nonexistent")
    results = [instant.astimezone(destination).strftime("%Y-%m-%d %H:%M:%S %Z (%z)")
               for instant in instants]
    return {"values": results, "detail": destination.key}


def currency_pair(query):
    match = re.fullmatch(
        r"([+-]?(?:[0-9]{1,24}(?:\.[0-9]{1,12})?|\.[0-9]{1,12}))\s+"
        r"([A-Za-z]{3})\s+(?:to|in|→)\s+([A-Za-z]{3})", query.strip(), re.IGNORECASE)
    if not match:
        raise ValueError("format")
    amount, base, quote = match.groups()
    return amount, base.upper(), quote.upper()


def convert_currency(query):
    amount, base, quote = currency_pair(query)
    if base == quote:
        return {"values": [f"{amount} {quote}"]}
    with urlopen(f"https://api.frankfurter.dev/v2/rate/{base}/{quote}", timeout=6) as response:
        data = json.loads(response.read(16384), parse_float=Decimal)
    rate = Decimal(data["rate"])
    with localcontext() as context:
        context.prec = 48
        value = format(Decimal(amount) * rate, ".12f").rstrip("0").rstrip(".")
    return {"values": [f"{value} {quote}"],
            "detail": f"Frankfurter · {data['date']} · 1 {base} = {rate} {quote}"}


def main():
    operation, *args = sys.argv[1:]
    try:
        handler = {"files": search, "open": lambda path: open_path(path, False),
                   "reveal": lambda path: open_path(path, True),
                   "time": convert_time, "currency": convert_currency}[operation]
        result = handler(*args)
    except ValueError as error:
        result = {"error": str(error) if str(error) in {
            "format", "nonexistent", "missing", "executable"} else "format"}
    except (OSError, KeyError, subprocess.SubprocessError):
        result = {"error": "unavailable"}
    print(json.dumps(result, ensure_ascii=True))


if __name__ == "__main__":
    def terminate(_signal, _frame):
        # Unwind subprocess.run so a cancelled query also stops its fd child.
        raise SystemExit(1)

    signal.signal(signal.SIGTERM, terminate)
    main()
