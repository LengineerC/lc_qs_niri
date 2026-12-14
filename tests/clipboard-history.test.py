"""Run with python3 tests/clipboard-history.test.py. Never touches the system clipboard."""
import contextlib
import io
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "scripts"))
import clipboard_history as history


class ClipboardPreviews(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.image = self.root / "示例 # 100%.PNG"
        self.image.touch()
        self.uri = self.image.as_uri()

    def entry(self, payload, kind="text", mime="text/uri-list"):
        meta = {"kind": kind, "mime": mime, "id": "1"}
        (self.root / "1.json").write_text(json.dumps(meta))
        (self.root / "1.data").write_bytes(payload)
        with contextlib.redirect_stdout(io.StringIO()) as output:
            history.list_entries(self.root)
        return json.loads(output.getvalue())

    def test_existing_uri_list_keeps_paste_payload(self):
        other = self.root / "two.jpg"
        other.touch()
        data = f"{self.uri}\r\n{other.as_uri()}\r\n".encode()
        entry = self.entry(data)
        self.assertEqual(entry["imageUrls"], [self.uri, other.as_uri()])
        self.assertEqual(entry["preview"], f"{self.image.name}, two.jpg")
        with patch.object(history.subprocess, "run") as copy:
            self.assertEqual(history.copy_entry(self.root, "1"), 0)
            copy.assert_called_once_with(["wl-copy", "--type", "text/uri-list"], input=data, check=True)

    def test_file_manager_and_text_links(self):
        for prefix in ("copy\n", "cut\n", "# comment\r\n", ""):
            self.assertEqual(history.local_images(prefix + self.uri), [self.image])

    def test_unavailable_and_non_image_links_stay_text(self):
        doc = self.root / "note.txt"
        doc.touch()
        for text in ("ordinary text", "file://remote/other.png", "file:///missing.png",
                     self.uri + "\n" + doc.as_uri(), "file:///bad%00.png"):
            entry = self.entry(text.encode())
            self.assertEqual(entry["preview"], text)
            self.assertEqual(entry["imageUrls"], [])

    def test_raw_image_uses_history_file(self):
        entry = self.entry(b"\x89PNG\r\n\x1a\n", "image", "image/png")
        self.assertEqual(entry["imageUrls"], [(self.root / "1.data").as_uri()])


if __name__ == "__main__":
    unittest.main()
