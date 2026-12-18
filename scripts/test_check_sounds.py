"""Tests for scripts/check_sounds.py (FND-04). Python stdlib only, runs on Linux."""

import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CHECKER = "scripts/check_sounds.py"


def entry(sound_id="crisp_chime", **overrides):
    """A valid manifest entry, with optional field overrides."""
    value = {
        "id": sound_id,
        "file": f"{sound_id}.caf",
        "kind": "tone",
        "title": sound_id.replace("_", " ").title(),
        "author": "Birdi project (generated)",
        "sourceURL": "generated:scripts/generate_tones.py",
        "license": "CC0-1.0",
    }
    value.update(overrides)
    return value


def build_dir(directory, entries, files=None, schema_version=1):
    """Write sounds.json and placeholder audio files into `directory`.

    `files` defaults to the file name of every entry whose file is a plain string.
    """
    directory = Path(directory)
    manifest = {"schemaVersion": schema_version, "sounds": entries}
    (directory / "sounds.json").write_text(json.dumps(manifest, indent=2) + "\n")
    if files is None:
        files = [e["file"] for e in entries if isinstance(e.get("file"), str)]
    for name in files:
        target = directory / name
        if "/" in name or ".." in name:
            continue
        target.write_bytes(b"caff")


def run_checker(directory):
    result = subprocess.run(
        [sys.executable, CHECKER, "--sounds-dir", str(directory)],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )
    return result.returncode, result.stdout + result.stderr


class CheckSoundsTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self._tmp.name)
        self.addCleanup(self._tmp.cleanup)

    def check(self, entries, files=None, **kwargs):
        build_dir(self.dir, entries, files, **kwargs)
        return run_checker(self.dir)

    def test_valid_manifest_passes(self):
        code, out = self.check([entry()])
        self.assertEqual(code, 0, out)
        self.assertIn("sounds.json OK: 1 sounds", out)

    def test_non_commercial_license_fails_naming_nc(self):
        code, out = self.check([entry(license="CC-BY-NC-4.0")])
        self.assertEqual(code, 1, out)
        self.assertIn("NC", out)
        self.assertIn("non-commercial", out)

    def test_no_derivatives_license_fails_naming_nd(self):
        code, out = self.check([entry(license="CC-BY-ND-4.0")])
        self.assertEqual(code, 1, out)
        self.assertIn("ND", out)
        self.assertIn("no-derivatives", out)

    def test_license_outside_allow_list_fails(self):
        code, out = self.check([entry(license="MIT")])
        self.assertEqual(code, 1, out)
        self.assertIn("not allowed", out)

    def test_each_allowed_license_passes(self):
        for license_id in ("CC0-1.0", "CC-BY-4.0", "CC-BY-3.0"):
            with self.subTest(license=license_id):
                code, out = self.check([entry(license=license_id)])
                self.assertEqual(code, 0, out)

    def test_listed_file_that_is_absent_fails(self):
        code, out = self.check([entry()], files=[])
        self.assertEqual(code, 1, out)
        self.assertIn("crisp_chime.caf", out)
        self.assertIn("missing", out)

    def test_audio_file_that_is_not_listed_fails(self):
        code, out = self.check([entry()], files=["crisp_chime.caf", "extra.caf"])
        self.assertEqual(code, 1, out)
        self.assertIn("extra.caf", out)
        self.assertIn("not listed", out)

    def test_file_containing_slash_fails(self):
        code, out = self.check([entry(file="sub/crisp_chime.caf")])
        self.assertEqual(code, 1, out)
        self.assertIn("bare file name", out)

    def test_file_containing_dot_dot_fails(self):
        code, out = self.check([entry(file="../crisp_chime.caf")])
        self.assertEqual(code, 1, out)
        self.assertIn("bare file name", out)

    def test_file_with_backslash_or_leading_dot_fails(self):
        for bad in ("a\\b.caf", ".hidden.caf"):
            with self.subTest(file=bad):
                code, out = self.check([entry(file=bad)])
                self.assertEqual(code, 1, out)
                self.assertIn("bare file name", out)


if __name__ == "__main__":
    unittest.main()
