#!/usr/bin/env python3

import json
import os
from pathlib import Path
import re
import shutil
import subprocess


PROFILE_INTERFACE = "org.freedesktop.UPower.PowerProfiles"
PROFILE_PATH = "/org/freedesktop/UPower/PowerProfiles"


def read_command(*command):
    try:
        return subprocess.check_output(
            command,
            env={**os.environ, "LC_ALL": "C"},
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=3,
        )
    except (OSError, subprocess.SubprocessError):
        return ""


def profile_backend():
    output = read_command(
        "busctl", "--system", "--json=short", "get-property",
        PROFILE_INTERFACE, PROFILE_PATH, PROFILE_INTERFACE, "Profiles",
    )
    if not output:
        return ""
    profiles = json.loads(output)["data"]
    for profile in profiles:
        for key in ("Driver", "CpuDriver", "PlatformDriver"):
            if profile.get(key, {}).get("data") == "tlp":
                return "tlp"
    return "system" if profiles else ""


def tlp_status():
    tlp_stat = shutil.which("tlp-stat")
    if not tlp_stat:
        return {"installed": False}

    output = read_command(tlp_stat, "-s")
    version = re.search(r"^--- TLP (\S+)", output, re.MULTILINE)
    # TLP before 1.11 used the label "State".
    state = re.search(r"^(?:tlp|State)\s*=\s*(enabled|disabled)\b", output, re.MULTILINE)
    return {
        "installed": True,
        "version": version.group(1) if version else "",
        "state": state.group(1) if state else "",
        "service": read_command("systemctl", "show", "--value", "-p", "ActiveState", "tlp.service").strip(),
    }


def read_text(path):
    try:
        return path.read_text().strip()
    except OSError:
        return ""


def threshold(path):
    value = read_text(path)
    return int(value) if value.isdecimal() and len(value) <= 3 and int(value) <= 100 else None


def charge_thresholds(power_supply=Path("/sys/class/power_supply")):
    batteries = []
    for device in sorted(power_supply.glob("*")):
        if read_text(device / "type") != "Battery" or read_text(device / "present") == "0":
            continue
        start = threshold(device / "charge_control_start_threshold")
        stop = threshold(device / "charge_control_end_threshold")
        if start is not None or stop is not None:
            batteries.append({"name": device.name, "start": start, "stop": stop})
    return batteries


if __name__ == "__main__":
    print(json.dumps({
        "backend": profile_backend(),
        "tlp": tlp_status(),
        "thresholds": charge_thresholds(),
    }))
