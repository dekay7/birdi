"""Tests for scripts/check_sounds.py (FND-04). Python stdlib only, runs on Linux."""

import contextlib
import hashlib
import io
import itertools
import json
import os
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CHECKER = "scripts/check_sounds.py"
sys.path.insert(0, str(ROOT / "scripts"))

import check_sounds  # noqa: E402
import generate_tones  # noqa: E402

FIXTURE_RATE = 1000  # a low sample rate keeps a 26 second CAF fixture at 52 KB
DEFAULT_CAF_SECONDS = 1
DEFAULT_LOOP_SECONDS = 90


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


def caf_fixture(seconds, rate=FIXTURE_RATE):
    """A real LPCM CAF of `seconds` of silence, written with the repo's own CAF writer."""
    return generate_tones.caf_bytes([0] * int(seconds * rate), rate)


def mp4_box(box_type, body):
    return struct.pack(">I4s", 8 + len(body), box_type) + body


def mp4_bytes(seconds, version=0, timescale=1000):
    """A hand-built MP4: an ftyp box plus a moov box holding one mvhd of the wanted duration."""
    ticks = int(seconds * timescale)
    tail = struct.pack(">IHH", 0x00010000, 0x0100, 0) + b"\x00" * 8  # rate, volume, reserved
    tail += b"\x00" * 36 + b"\x00" * 24 + struct.pack(">I", 1)  # matrix, predefined, next track
    if version == 1:
        head = struct.pack(">B3xQQIQ", 1, 0, 0, timescale, ticks)
    else:
        head = struct.pack(">B3xIIII", 0, 0, 0, timescale, ticks)
    ftyp = mp4_box(b"ftyp", b"M4A \x00\x00\x00\x00M4A isom")
    return ftyp + mp4_box(b"moov", mp4_box(b"mvhd", head + tail))


def audio_fixture(name, durations):
    """Real audio bytes for a file name: an MP4 for .m4a, otherwise an LPCM CAF."""
    if name.endswith(".m4a"):
        return mp4_bytes(durations.get(name, DEFAULT_LOOP_SECONDS))
    return caf_fixture(durations.get(name, DEFAULT_CAF_SECONDS))


def build_dir(directory, entries, files=None, schema_version=1, durations=None):
    """Write sounds.json and small real audio files into `directory`.

    `files` defaults to the file name of every entry whose file is a plain string.
    `durations` maps a file name to the seconds its fixture should report (defaults: 1 s
    for a CAF, 90 s for an .m4a).
    """
    directory = Path(directory)
    durations = durations or {}
    manifest = {"schemaVersion": schema_version, "sounds": entries}
    (directory / "sounds.json").write_text(json.dumps(manifest, indent=2) + "\n")
    if files is None:
        files = [e["file"] for e in entries if isinstance(e.get("file"), str)]
    for name in files:
        target = directory / name
        if "/" in name or ".." in name:
            continue
        target.write_bytes(audio_fixture(name, durations))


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

    def check_raw(self, entries, file_name, payload):
        """Run the checker on a directory whose listed file holds exactly `payload`."""
        build_dir(self.dir, entries)
        (self.dir / file_name).write_bytes(payload)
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

    # ---- per-kind rules (D-19): fail closed on duration, extension and unreadable headers ----

    def test_tone_longer_than_25_seconds_fails_naming_the_limit(self):
        code, out = self.check([entry()], durations={"crisp_chime.caf": 26})
        self.assertEqual(code, 1, out)
        self.assertIn("crisp_chime.caf", out)
        self.assertIn("25 second", out)

    def test_tone_of_20_seconds_passes(self):
        code, out = self.check([entry()], durations={"crisp_chime.caf": 20})
        self.assertEqual(code, 0, out)

    def test_tone_listed_as_m4a_fails(self):
        code, out = self.check([entry(file="crisp_chime.m4a")])
        self.assertEqual(code, 1, out)
        self.assertIn("tone", out)
        self.assertIn(".caf", out)

    def test_tone_with_a_cut_off_caf_header_is_a_violation_not_a_crash(self):
        for payload in (b"caff", b"caff\x00\x01\x00\x00", b"", b"not a caf file at all"):
            with self.subTest(payload=payload):
                code, out = self.check_raw([entry()], "crisp_chime.caf", payload)
                self.assertEqual(code, 1, out)
                self.assertIn("crisp_chime.caf", out)
                self.assertNotIn("Traceback", out)

    def test_loop_of_59_or_181_seconds_fails_naming_the_range(self):
        for seconds in (59, 181):
            with self.subTest(seconds=seconds):
                loop = entry("gentle_birds", file="gentle_birds.m4a", kind="loop")
                code, out = self.check([loop], durations={"gentle_birds.m4a": seconds})
                self.assertEqual(code, 1, out)
                self.assertIn("gentle_birds.m4a", out)
                self.assertIn("60 to 180", out)

    def test_loop_of_60_90_and_180_seconds_passes(self):
        for seconds in (60, 90, 180):
            with self.subTest(seconds=seconds):
                loop = entry("gentle_birds", file="gentle_birds.m4a", kind="loop")
                code, out = self.check([loop], durations={"gentle_birds.m4a": seconds})
                self.assertEqual(code, 0, out)

    def test_loop_listed_as_caf_fails(self):
        loop = entry("gentle_birds", file="gentle_birds.caf", kind="loop")
        code, out = self.check([loop])
        self.assertEqual(code, 1, out)
        self.assertIn("loop", out)
        self.assertIn(".m4a", out)

    def test_loop_with_an_unreadable_mp4_is_a_violation_not_a_crash(self):
        loop = entry("gentle_birds", file="gentle_birds.m4a", kind="loop")
        for payload in (b"", b"\x00\x00\x00", mp4_bytes(90)[:20], b"ftyp" * 8):
            with self.subTest(payload=payload):
                code, out = self.check_raw([loop], "gentle_birds.m4a", payload)
                self.assertEqual(code, 1, out)
                self.assertIn("gentle_birds.m4a", out)
                self.assertNotIn("Traceback", out)

    def test_spike_caf_of_45_seconds_still_passes(self):
        spike = entry("spike_be_45s", file="spike_be_45s.caf", kind="spike")
        code, out = self.check([spike], durations={"spike_be_45s.caf": 45})
        self.assertEqual(code, 0, out)

    def test_missing_file_still_reports_the_missing_message_only(self):
        code, out = self.check([entry()], files=[])
        self.assertEqual(code, 1, out)
        self.assertIn("listed file is missing", out)
        self.assertNotIn("Traceback", out)

    # ---- the header readers ----

    def test_caf_duration_reads_frames_over_rate(self):
        path = self.dir / "a.caf"
        path.write_bytes(caf_fixture(7, rate=2000))
        self.assertAlmostEqual(check_sounds.caf_duration_seconds(path), 7.0, places=3)

    def test_caf_duration_treats_a_data_size_of_minus_one_as_to_end_of_file(self):
        body = generate_tones.caf_bytes([0] * 3000, FIXTURE_RATE)
        marker = body.index(b"data")
        patched = body[: marker + 4] + struct.pack(">q", -1) + body[marker + 12 :]
        path = self.dir / "a.caf"
        path.write_bytes(patched)
        self.assertAlmostEqual(check_sounds.caf_duration_seconds(path), 3.0, places=3)

    def test_caf_duration_rejects_a_non_lpcm_format(self):
        data = bytearray(caf_fixture(1))
        data[data.index(b"lpcm") : data.index(b"lpcm") + 4] = b"aac "
        path = self.dir / "a.caf"
        path.write_bytes(bytes(data))
        with self.assertRaises(ValueError):
            check_sounds.caf_duration_seconds(path)

    def test_mp4_duration_reads_version_0_and_version_1_mvhd(self):
        for version in (0, 1):
            with self.subTest(version=version):
                path = self.dir / f"v{version}.m4a"
                path.write_bytes(mp4_bytes(75.5, version=version, timescale=44100))
                self.assertAlmostEqual(check_sounds.mp4_duration_seconds(path), 75.5, places=2)

    def test_mp4_duration_follows_a_64_bit_box_size(self):
        plain = mp4_bytes(80)
        ftyp_size = struct.unpack(">I", plain[:4])[0]
        moov_body = plain[ftyp_size + 8 :]
        wide_moov = struct.pack(">I4sQ", 1, b"moov", 16 + len(moov_body)) + moov_body
        path = self.dir / "wide.m4a"
        path.write_bytes(plain[:ftyp_size] + wide_moov)
        self.assertAlmostEqual(check_sounds.mp4_duration_seconds(path), 80.0, places=2)

    def test_mp4_duration_raises_when_there_is_no_moov(self):
        path = self.dir / "a.m4a"
        path.write_bytes(mp4_box(b"ftyp", b"M4A \x00\x00\x00\x00"))
        with self.assertRaises(ValueError):
            check_sounds.mp4_duration_seconds(path)

    def test_limits_are_the_documented_numbers(self):
        self.assertEqual(
            (check_sounds.TONE_MAX_SECONDS, check_sounds.LOOP_MIN_SECONDS, check_sounds.LOOP_MAX_SECONDS),
            (25, 60, 180),
        )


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
            entry("wind_chime", id="soft_bell"),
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


def loop_entry(sound_id, **overrides):
    """A valid loop entry: an .m4a recording credited to a Freesound page."""
    value = entry(
        sound_id,
        file=f"{sound_id}.m4a",
        kind="loop",
        author="Some Recordist",
        sourceURL="https://freesound.org/people/some/sounds/1/",
    )
    value.update(overrides)
    return value


def final_entries():
    """The complete library: five loops, two tones, one spike file."""
    return (
        [entry(i) for i in check_sounds.FINAL_TONE_IDS]
        + [loop_entry(i) for i in check_sounds.FINAL_LOOP_IDS]
        + [entry("spike_be_20s", file="spike_be_20s.caf", kind="spike")]
    )


def reported_ids(violations):
    return sorted(label for label, _message in violations)


class FinalLibraryTests(unittest.TestCase):
    """The final library rule (SND-01, D-19): five loops and two tones must all be present and well-formed."""

    def test_the_final_ids_are_the_five_loops_and_the_two_tones(self):
        self.assertEqual(
            check_sounds.FINAL_LOOP_IDS,
            ("gentle_birds", "soft_rain", "ocean_waves", "forest_stream", "morning_forest"),
        )
        self.assertEqual(check_sounds.FINAL_TONE_IDS, ("crisp_chime", "soft_bell"))

    def test_a_complete_manifest_reports_nothing(self):
        self.assertEqual(check_sounds.final_library_violations(final_entries()), [])

    def test_a_missing_loop_is_reported_by_id(self):
        entries = [e for e in final_entries() if e["id"] != "morning_forest"]
        violations = check_sounds.final_library_violations(entries)
        self.assertEqual(reported_ids(violations), ["id:morning_forest"])
        self.assertIn("morning_forest", violations[0][1])

    def test_a_missing_tone_is_reported_by_id(self):
        entries = [e for e in final_entries() if e["id"] != "soft_bell"]
        violations = check_sounds.final_library_violations(entries)
        self.assertEqual(reported_ids(violations), ["id:soft_bell"])
        self.assertIn("soft_bell", violations[0][1])

    def test_a_loop_listed_as_a_tone_or_as_a_caf_is_reported(self):
        for overrides in ({"kind": "tone"}, {"file": "soft_rain.caf"}, {"kind": "tone", "file": "soft_rain.caf"}):
            with self.subTest(overrides=overrides):
                entries = [loop_entry("soft_rain", **overrides) if e["id"] == "soft_rain" else e for e in final_entries()]
                violations = check_sounds.final_library_violations(entries)
                self.assertEqual(reported_ids(violations), ["id:soft_rain"])

    def test_a_tone_listed_as_a_loop_or_as_an_m4a_is_reported(self):
        for overrides in ({"kind": "loop"}, {"file": "crisp_chime.m4a"}, {"kind": "spike"}):
            with self.subTest(overrides=overrides):
                entries = [entry("crisp_chime", **overrides) if e["id"] == "crisp_chime" else e for e in final_entries()]
                violations = check_sounds.final_library_violations(entries)
                self.assertEqual(reported_ids(violations), ["id:crisp_chime"])

    def test_every_missing_id_is_reported_and_extra_entries_are_ignored(self):
        violations = check_sounds.final_library_violations([entry("spike_be_20s", file="spike_be_20s.caf", kind="spike")])
        self.assertEqual(
            reported_ids(violations),
            sorted("id:" + i for i in check_sounds.FINAL_LOOP_IDS + check_sounds.FINAL_TONE_IDS),
        )

    def test_entries_that_are_not_well_formed_do_not_crash_the_rule(self):
        entries = final_entries() + [{"id": 7}, {"file": None}, {}]
        self.assertEqual(check_sounds.final_library_violations(entries), [])


class FinalLibraryFlagTests(unittest.TestCase):
    """`--sounds-dir` alone keeps the older, looser run; the default run and `--require-final-library` enforce the rule."""

    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self._tmp.name)
        self.addCleanup(self._tmp.cleanup)

    def run_with(self, *extra):
        result = subprocess.run(
            [sys.executable, CHECKER, "--sounds-dir", str(self.dir), *extra],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        return result.returncode, result.stdout + result.stderr

    def test_a_partial_library_passes_with_sounds_dir_alone(self):
        build_dir(self.dir, [entry()])
        code, out = self.run_with()
        self.assertEqual(code, 0, out)

    def test_a_partial_library_fails_with_require_final_library(self):
        build_dir(self.dir, [entry()])
        code, out = self.run_with("--require-final-library")
        self.assertEqual(code, 1, out)
        self.assertIn("morning_forest", out)
        self.assertIn("soft_bell", out)

    def test_a_complete_library_passes_with_require_final_library(self):
        build_dir(self.dir, final_entries())
        code, out = self.run_with("--require-final-library")
        self.assertEqual(code, 0, out)
        self.assertIn("sounds.json OK: 8 sounds", out)

    def test_the_default_run_enforces_the_rule(self):
        # Without --sounds-dir the checker reads the shipped folder, so point that default at a partial library.
        build_dir(self.dir, [entry()])
        original = check_sounds.DEFAULT_SOUNDS_DIR
        check_sounds.DEFAULT_SOUNDS_DIR = self.dir
        self.addCleanup(setattr, check_sounds, "DEFAULT_SOUNDS_DIR", original)
        with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(check_sounds.main([]), 1)

    def test_the_shipped_library_is_complete(self):
        result = subprocess.run([sys.executable, CHECKER], cwd=ROOT, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertTrue(result.stdout.startswith("sounds.json OK:"), result.stdout)


if __name__ == "__main__":
    unittest.main()
