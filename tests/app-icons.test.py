"""Exercise a cached theme miss and late icon installation in a single QS process."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


repo = Path(__file__).resolve().parent.parent
with tempfile.TemporaryDirectory(prefix="lc-app-icons-") as directory:
    root = Path(directory)
    for path in ("common/AppIcons.qml", "scripts/app_icons.py"):
        (root / path).parent.mkdir()
        shutil.copy(repo / path, root / path)
    (root / "runtime").mkdir(mode=0o700)
    icons = root / "data/icons/hicolor/scalable/apps"
    icons.mkdir(parents=True)
    (root / "shell.qml").write_text(r'''
import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

ShellRoot {
    FileView {
        id: file
        path: Quickshell.env("XDG_DATA_HOME") + "/icons/hicolor/scalable/apps/lcprobezz.svg"
        preload: false
    }
    Window {
        visible: true
        Image {
            id: icon
            source: AppIcons.source("lcprobezz", "")
            onStatusChanged: {
                if (status === Image.Ready && source.toString() === AppIcons.source(file.path)) {
                    console.log("ICON_READY")
                    Qt.quit()
                }
            }
        }
    }
    Timer {
        interval: 500
        running: true
        onTriggered: {
            if (!icon.source.toString())
                console.log("INITIAL_MISS")
            file.setText('<svg xmlns="http://www.w3.org/2000/svg" width="4" height="4"><circle r="2"/></svg>')
        }
    }
}
''')
    env = dict(os.environ, HOME=directory, QT_QPA_PLATFORM="offscreen",
               QT_QUICK_BACKEND="software", QT_QPA_PLATFORMTHEME="basic",
               XDG_RUNTIME_DIR=str(root / "runtime"), XDG_DATA_HOME=str(root / "data"),
               XDG_CONFIG_HOME=str(root / "config"), XDG_CACHE_HOME=str(root / "cache"),
               XDG_STATE_HOME=str(root / "state"))
    result = subprocess.run(["quickshell", "-p", directory], env=env,
                            capture_output=True, text=True, timeout=10)
    output = result.stdout + result.stderr
    assert result.returncode == 0 and "INITIAL_MISS" in output and "ICON_READY" in output, output
    print("PASS: a newly installed application icon replaces the cached miss without reloading")
