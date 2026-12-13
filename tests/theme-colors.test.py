"""Exercise the real Matugen CLI and settings card without touching desktop state."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


repo = Path(__file__).resolve().parent.parent
with tempfile.TemporaryDirectory(prefix="lc-theme-test-") as directory:
    root = Path(directory)
    for folder in ["common", "theme", "modules/settings"]:
        shutil.copytree(repo / folder, root / folder)
    shutil.copy(repo / "tests/theme-colors.qml", root / "shell.qml")
    (root / "runtime").mkdir(mode=0o700)
    env = dict(os.environ, QT_QPA_PLATFORM="offscreen", QT_QUICK_BACKEND="software",
               HOME=directory, XDG_RUNTIME_DIR=str(root / "runtime"),
               XDG_CONFIG_HOME=str(root / "config"), XDG_STATE_HOME=str(root / "state"),
               XDG_CACHE_HOME=str(root / "cache"), XDG_DATA_HOME=str(root / "data"),
               GSETTINGS_BACKEND="memory")
    for phase in ("edit", "restore"):
        result = subprocess.run(["quickshell", "-p", directory], env=dict(env, PHASE=phase),
                                capture_output=True, text=True, timeout=15)
        output = result.stdout + result.stderr
        assert result.returncode == 0 and "THEME_OK" in output, output
        assert "ERROR" not in output and "WARN qml" not in output, output
    print("PASS: theme sources, modes, per-role adjustments, reset and restart")
