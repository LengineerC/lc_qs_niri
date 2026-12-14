"""Resolve theme cache misses using the standard XDG application icon locations."""
import json
import os
from pathlib import Path
import sys


def theme_directories(icons):
    yield icons
    hicolor = icons / "hicolor"

    def priority(path):
        size = path.parent.name
        if size == "scalable":
            return float("inf")
        width = size.partition("x")[0]
        return int(width) if width.isdecimal() else 0

    # Prefer scalable artwork and large rasters for magnified Dock icons.
    yield from sorted(hicolor.glob("*/apps"), key=priority, reverse=True)


def icon_directories():
    home = Path.home()
    data_home = Path(os.getenv("XDG_DATA_HOME") or home / ".local/share")
    data_dirs = (os.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    yield from theme_directories(home / ".icons")
    for root in dict.fromkeys([data_home, *(Path(d) for d in data_dirs if d.startswith("/"))]):
        yield from theme_directories(root / "icons")
        yield root / "pixmaps"


def resolve(names):
    missing = {name for name in names if name and "/" not in name and name not in (".", "..")}
    paths = {}
    for directory in icon_directories():
        if not missing:
            break
        if not directory.is_dir():
            continue
        for name in tuple(missing):
            suffixes = ("",) if name.endswith((".png", ".svg", ".xpm")) else (".svg", ".png", ".xpm")
            for suffix in suffixes:
                icon = directory / (name + suffix)
                if icon.is_file():
                    paths[name] = icon.as_uri()
                    missing.remove(name)
                    break
    return paths


if __name__ == "__main__":
    print(json.dumps(resolve(sys.argv[1:])))
