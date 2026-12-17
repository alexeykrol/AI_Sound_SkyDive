"""Run offline with python3 -BO -m unittest test_fetch_model."""

import hashlib
from pathlib import Path
import runpy
import subprocess
import tempfile
import unittest
from unittest.mock import patch

fetch = runpy.run_path(str(Path(__file__).with_name("fetch-model.py")))
download = fetch["download"]
DATA = b"good"
ENTRY = {"size": len(DATA), "sha256": hashlib.sha256(DATA).hexdigest()}
ITEM = ("nested/config.json", ENTRY)


class FetchModelTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(dir=Path(__file__).resolve().parent)
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.model = self.root / ".build" / fetch["REVISION"]
        self.dest = self.model / ITEM[0]
        self.run_curl = self.enterContext(patch("subprocess.run"))

    def test_manifest(self):
        files = fetch["load_manifest"]()
        self.assertEqual(len(files), 12)
        self.assertIn("model.safetensors", files)
        self.assertIn("speech_tokenizer/model.safetensors", files)

    def test_paths(self):
        for path in ("../x.json", "/x.txt", "a/../b.txt", "a//b.txt", "a.py",
                     "a%2fb.json", "a?b.txt", "a\\b.json", "a{b}.json"):
            with self.subTest(path=path), self.assertRaises(ValueError):
                download((path, ENTRY), self.root)
        self.run_curl.assert_not_called()

    def test_symlinks(self):
        for link in (self.root / ".build", self.model, self.dest.parent, self.dest):
            with self.subTest(link=link):
                link.parent.mkdir(parents=True, exist_ok=True)
                link.symlink_to(self.root)
                with self.assertRaises(OSError):
                    download(ITEM, self.root)
                link.unlink()
        self.run_curl.assert_not_called()

    def test_replace_and_reuse(self):
        self.dest.parent.mkdir(parents=True)
        self.dest.write_bytes(b"oops")
        legacy = self.dest.with_suffix(".part")
        legacy.symlink_to(self.root / "untouched")
        self.run_curl.side_effect = lambda cmd, stdout, check: stdout.write(DATA)
        download(ITEM, self.root)
        download(ITEM, self.root)
        self.run_curl.assert_called_once()
        self.assertEqual(self.dest.read_bytes(), DATA)
        self.assertFalse(legacy.exists())
        self.assertTrue(legacy.is_symlink())

    def test_failed_fetch_preserves_destination(self):
        self.dest.parent.mkdir(parents=True)
        self.dest.write_bytes(b"old")
        for problem in (b"bad!", b"x", None):
            def fail(cmd, stdout, check):
                if problem is None:
                    raise subprocess.CalledProcessError(22, cmd)
                stdout.write(problem)

            self.run_curl.side_effect = fail
            with self.subTest(problem=problem), self.assertRaises(
                subprocess.CalledProcessError if problem is None else ValueError
            ):
                download(ITEM, self.root)
            self.assertEqual(self.dest.read_bytes(), b"old")
            self.assertEqual(list(self.dest.parent.iterdir()), [self.dest])


if __name__ == "__main__":
    unittest.main()
