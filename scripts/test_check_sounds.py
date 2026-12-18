"""Tests for scripts/check_sounds.py (FND-04). Python stdlib only, runs on Linux."""

import hashlib
import itertools
import json
import os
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


    def test_duplicate_id_fails(self):
        entries = [entry("crisp_chime"), entry("soft_bell", id="crisp_chime")]
        code, out = self.check(entries)
        self.assertEqual(code, 1, out)
        self.assertIn("duplicate id 'crisp_chime'", out)

    def test_duplicate_file_fails(self):
        entries = [entry("crisp_chime"), entry("soft_bell", file="crisp_chime.caf")]
        code, out = self.check(entries, files=["crisp_chime.caf"])
        self.assertEqual(code, 1, out)
        self.assertIn("duplicate file 'crisp_chime.caf'", out)

    def test_empty_title_fails(self):
        code, out = self.check([entry(title="")])
        self.assertEqual(code, 1, out)
        self.assertIn("'title'", out)

    def test_whitespace_only_and_non_string_fields_fail(self):
        for field, bad in (("author", "   "), ("sourceURL", 7), ("kind", None)):
            with self.subTest(field=field):
                code, out = self.check([entry(**{field: bad})])
                self.assertEqual(code, 1, out)
                self.assertIn(f"'{field}'", out)

    def test_missing_field_fails(self):
        broken = entry()
        del broken["author"]
        code, out = self.check([broken])
        self.assertEqual(code, 1, out)
        self.assertIn("'author'", out)

    def test_empty_sounds_list_with_an_audio_file_fails(self):
        code, out = self.check([], files=["stray.caf"])
        self.assertEqual(code, 1, out)
        self.assertIn("stray.caf", out)
        self.assertIn("not listed", out)

    def test_empty_sounds_list_without_audio_files_passes(self):
        code, out = self.check([], files=[])
        self.assertEqual(code, 0, out)
        self.assertIn("sounds.json OK: 0 sounds", out)

    def test_every_audio_extension_must_be_listed(self):
        extras = ["a.m4a", "b.wav", "c.mp3", "d.aiff", "e.aac", "F.CAF"]
        code, out = self.check([entry()], files=["crisp_chime.caf"] + extras)
        self.assertEqual(code, 1, out)
        for name in extras:
            self.assertIn(name, out)

    def test_nested_audio_file_fails(self):
        build_dir(self.dir, [entry()])
        (self.dir / "nested").mkdir()
        (self.dir / "nested" / "hidden.caf").write_bytes(b"caff")
        code, out = run_checker(self.dir)
        self.assertEqual(code, 1, out)
        self.assertIn("nested/hidden.caf", out)

    def test_non_audio_files_are_ignored(self):
        build_dir(self.dir, [entry()])
        (self.dir / "README.txt").write_text("notes")
        code, out = run_checker(self.dir)
        self.assertEqual(code, 0, out)

    def test_bad_id_kind_extension_and_source_url_fail(self):
        cases = (
            ("id", "Crisp-Chime", "^[a-z0-9_]+$"),
            ("id", "crisp\n", "^[a-z0-9_]+$"),
            ("kind", "ringtone", "kind"),
            ("file", "crisp_chime.wav", ".caf or .m4a"),
            ("sourceURL", "http://example.com/x", "sourceURL"),
        )
        for field, value, expected in cases:
            with self.subTest(field=field, value=value):
                overrides = {field: value}
                files = [overrides.get("file", "crisp_chime.caf")]
                code, out = self.check([entry(**overrides)], files=files)
                self.assertEqual(code, 1, out)
                self.assertIn(expected, out)

    def test_wav_file_is_accepted_for_kind_spike(self):
        code, out = self.check([entry("spike_pcm_20s", file="spike_pcm_20s.wav", kind="spike")])
        self.assertEqual(code, 0, out)
        self.assertIn("sounds.json OK: 1 sounds", out)

    def test_wav_file_is_rejected_for_kind_tone_and_loop(self):
        for kind in ("tone", "loop"):
            with self.subTest(kind=kind):
                code, out = self.check([entry("crisp_chime", file="crisp_chime.wav", kind=kind)])
                self.assertEqual(code, 1, out)
                self.assertIn(".caf or .m4a", out)
                self.assertIn("only for kind spike", out)

    def test_spike_entries_still_need_an_allowed_extension_and_a_listed_file(self):
        code, out = self.check([entry("odd", file="odd.mp3", kind="spike")])
        self.assertEqual(code, 1, out)
        self.assertIn(".caf, .m4a or .wav", out)
        code, out = self.check([entry("spike_pcm_20s", file="spike_pcm_20s.wav", kind="spike")], files=[])
        self.assertEqual(code, 1, out)
        self.assertIn("listed file is missing", out)

    def test_an_unlisted_wav_file_still_fails(self):
        code, out = self.check([entry()], files=["crisp_chime.caf", "stray.wav"])
        self.assertEqual(code, 1, out)
        self.assertIn("stray.wav", out)
        self.assertIn("not listed", out)

    def test_wrong_schema_version_fails(self):
        for version in (2, 0, "1", True, None):
            with self.subTest(version=version):
                code, out = self.check([entry()], schema_version=version)
                self.assertEqual(code, 1, out)
                self.assertIn("schemaVersion", out)

    def test_missing_manifest_and_invalid_json_fail(self):
        (self.dir / "crisp_chime.caf").write_bytes(b"caff")
        code, out = run_checker(self.dir)
        self.assertEqual(code, 1, out)
        self.assertIn("manifest is missing", out)
        (self.dir / "sounds.json").write_text("{not json")
        code, out = run_checker(self.dir)
        self.assertEqual(code, 1, out)
        self.assertIn("not valid JSON", out)

    def test_manifest_with_wrong_shape_fails(self):
        for body in ("[]", '{"schemaVersion": 1}', '{"schemaVersion": 1, "sounds": {}}',
                     '{"schemaVersion": 1, "sounds": ["x"]}'):
            with self.subTest(body=body):
                (self.dir / "sounds.json").write_text(body)
                code, out = run_checker(self.dir)
                self.assertEqual(code, 1, out)

    def test_missing_directory_fails(self):
        code, out = run_checker(self.dir / "does_not_exist")
        self.assertEqual(code, 1, out)

    def test_all_violations_are_reported_sorted(self):
        entries = [
            entry("soft_bell", license="CC-BY-NC-4.0"),
            entry("crisp_chime", license="MIT"),
        ]
        build_dir(self.dir, entries, files=["crisp_chime.caf", "zzz_extra.caf"])
        code, out = run_checker(self.dir)
        self.assertEqual(code, 1, out)
        lines = [line for line in out.splitlines() if ": " in line and "FAILED" not in line]
        self.assertGreaterEqual(len(lines), 4, out)
        self.assertEqual(lines, sorted(lines), out)
        self.assertIn("soft_bell.caf: listed file is missing", out)
        self.assertIn("zzz_extra.caf: audio file is not listed", out)

    def test_result_does_not_depend_on_entry_order(self):
        entries = [
            entry("crisp_chime", license="CC-BY-NC-4.0"),
            entry("soft_bell", title=""),
            entry("rising_tone", id="soft_bell"),
        ]
        results = set()
        for ordering in itertools.permutations(entries):
            with tempfile.TemporaryDirectory() as tmp:
                build_dir(tmp, list(ordering), files=["crisp_chime.caf", "extra.caf"])
                results.add(run_checker(tmp))
        self.assertEqual(len(results), 1, results)
        self.assertEqual(results.pop()[0], 1)

    def test_checker_is_read_only(self):
        entries = [entry("crisp_chime"), entry("soft_bell", license="CC-BY-NC-4.0")]
        build_dir(self.dir, entries, files=["crisp_chime.caf", "extra.caf"])

        def snapshot():
            state = {}
            for name in sorted(os.listdir(self.dir)):
                path = self.dir / name
                digest = hashlib.sha256(path.read_bytes()).hexdigest()
                state[name] = (digest, path.stat().st_mtime_ns)
            return state

        before = snapshot()
        run_checker(self.dir)  # a failing run must not touch anything either
        build_ok = tempfile.TemporaryDirectory()
        self.addCleanup(build_ok.cleanup)
        self.assertEqual(snapshot(), before)

        ok_dir = Path(build_ok.name)
        build_dir(ok_dir, [entry()])
        listing = sorted(os.listdir(ok_dir))
        hashes = {n: hashlib.sha256((ok_dir / n).read_bytes()).hexdigest() for n in listing}
        code, out = run_checker(ok_dir)
        self.assertEqual(code, 0, out)
        self.assertEqual(sorted(os.listdir(ok_dir)), listing)
        self.assertEqual(
            {n: hashlib.sha256((ok_dir / n).read_bytes()).hexdigest() for n in listing},
            hashes,
        )


if __name__ == "__main__":
    unittest.main()
