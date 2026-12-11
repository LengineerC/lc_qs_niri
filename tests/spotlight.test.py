"""Run with python3 tests/spotlight.test.py."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

HELPER = Path(__file__).resolve().parents[1] / "scripts" / "spotlight.py"


def call(*args):
    return json.loads(subprocess.check_output(
        [sys.executable, HELPER, *args], text=True, timeout=5))


class SpotlightTools(unittest.TestCase):
    @unittest.skipUnless(shutil.which("fd") or shutil.which("fdfind"), "fd is needed for file mode")
    def test_literal_file_search_and_folder_navigation(self):
        with tempfile.TemporaryDirectory() as directory:
            folder = Path(directory) / "[notes]"
            folder.mkdir()
            path = folder / "Notes [draft].txt"
            path.touch()
            (folder / "Notes draft.txt").touch()
            self.assertEqual(call("files", "[draft]", directory)["rows"], [
                {"name": path.name, "path": str(path), "directory": False},
            ])
            names = {entry["name"] for entry in call("files", "", str(folder))["rows"]}
            self.assertEqual(names, {"Notes [draft].txt", "Notes draft.txt"})

    def test_refuses_to_launch_executable_content(self):
        with tempfile.TemporaryDirectory() as directory:
            launcher = Path(directory) / "app.desktop"
            launcher.touch()
            self.assertEqual(call("open", str(launcher)), {"error": "executable"})

    def test_daylight_saving_overlap_and_gap(self):
        ambiguous = call("time", "2025-11-02 01:30 America/New_York to Asia/Shanghai")
        self.assertEqual(ambiguous["values"], [
            "2025-11-02 13:30:00 CST (+0800)", "2025-11-02 14:30:00 CST (+0800)",
        ])
        self.assertEqual(call("time", "2025-03-09 02:30 America/New_York to UTC"),
                         {"error": "nonexistent"})

    def test_currency_input_and_identity(self):
        self.assertEqual(call("currency", "10.25 CNY to CNY"), {"values": ["10.25 CNY"]})
        self.assertEqual(call("currency", "10 CNY to BAD/URL"), {"error": "format"})


if __name__ == "__main__":
    unittest.main()
