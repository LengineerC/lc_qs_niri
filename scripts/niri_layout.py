#!/usr/bin/env python3

import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path


FRAGMENT = "lc_qs_niri/layout.kdl"
INCLUDE = f'include "{FRAGMENT}"'
MANAGED = "// Managed by lc_qs_niri."
RULES = '''layer-rule {
    match namespace="^quickshell$"
    place-within-backdrop false
}

layer-rule {
    match namespace="^quickshell:wallpaper$"
    place-within-backdrop false
}

layer-rule {
    match namespace="^quickshell:overview-wallpaper$"
    place-within-backdrop true
}
'''
DIRECTIVE = re.compile(
    r'(?m)(?:^[ \t]*|(?<=[{;])[ \t]*)(?:include[ \t]+"([^"\n]+)"'
    r'|empty-workspace-above-first(?:[ \t]+(true|false))?)(?=[ \t]*(?:$|[;}\n]|//))'
)


def configured_first_workspace(file, stack=()):
    path = file.resolve()
    if path in stack or not path.is_file():
        return None
    text = re.sub(r"/\*.*?\*/", "", path.read_text(), flags=re.S)
    value = None
    for match in DIRECTIVE.finditer(text):
        include, first = match.groups()
        if include:
            included = configured_first_workspace(path.parent / include, (*stack, path))
            if included is not None:
                value = included
        else:
            value = first != "false"
    return value


def run_niri(*args):
    result = subprocess.run(["niri", *args], capture_output=True, text=True, timeout=5)
    if result.returncode:
        raise RuntimeError((result.stderr or result.stdout).strip())


def sync(config, requested, backdrop_color):
    if not re.fullmatch(r"#[0-9a-fA-F]{6}", backdrop_color):
        raise ValueError("Invalid Overview backdrop color")
    config = config.resolve(strict=True)
    fragment = config.parent / FRAGMENT
    if fragment.exists() and not fragment.read_text().startswith(MANAGED):
        raise RuntimeError(f"{fragment} is already in use")
    original = config.read_text()
    include_pattern = rf'(?m)^[ \t]*{re.escape(INCLUDE)}[ \t]*(?://[^\n]*)?$'
    # Keep the generated override after user includes so both true and false apply.
    primary = re.sub(include_pattern, "", original).rstrip() + "\n\n" + INCLUDE + "\n"
    if re.search(include_pattern, original) and original.rstrip().endswith(INCLUDE):
        primary = original

    above_first = (bool(configured_first_workspace(config)) if requested == "read"
                   else requested == "true")
    content = (f"{MANAGED}\n\n{RULES}\nlayout {{\n"
               '    background-color "transparent"\n'
               f"    empty-workspace-above-first {str(above_first).lower()}\n}}\n"
               f'\noverview {{\n    backdrop-color "{backdrop_color}"\n}}\n')
    if primary == original and fragment.is_file() and fragment.read_text() == content:
        return above_first

    fragment.parent.mkdir(parents=True, exist_ok=True)
    # Validate the whole config using a staged fragment before replacing any live file.
    with tempfile.TemporaryDirectory(dir=config.parent, prefix=".lc-qs-layout-") as staging:
        stage = Path(staging)
        draft = stage / "layout.kdl"
        draft.write_text(content)
        with tempfile.NamedTemporaryFile(dir=config.parent, suffix=".kdl") as candidate:
            validation = re.sub(include_pattern,
                                lambda _: f'include "{draft.relative_to(config.parent)}"',
                                primary)
            candidate.write(validation.encode())
            candidate.flush()
            run_niri("validate", "--config", candidate.name)
        if primary != original:
            main = stage / "config.kdl"
            main.write_text(primary)
            main.chmod(config.stat().st_mode & 0o777)
        draft.replace(fragment)
        if primary != original:
            main.replace(config)
    run_niri("msg", "action", "load-config-file")
    return above_first


if __name__ == "__main__":
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    config_file = Path(os.environ.get("NIRI_CONFIG") or config_home / "niri" / "config.kdl")
    try:
        print(json.dumps({"aboveFirst": sync(config_file, sys.argv[1], sys.argv[2])}))
    except (OSError, RuntimeError, ValueError, subprocess.SubprocessError) as error:
        print(json.dumps({"error": str(error)}))
