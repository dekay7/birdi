"""Tests for scripts/generate_tones.py (D-06). Python stdlib only, runs on Linux."""

import hashlib
import json
import math
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
GENERATOR = "scripts/generate_tones.py"
SOUNDS_DIR = ROOT / "Birdi" / "Resources" / "Sounds"
TONE_IDS = ["crisp_chime", "bright_birdsong", "soft_bell", "rising_tone"]
MAX_SECONDS = 25.0


def sha256(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def generate(out_dir, *extra):
    return subprocess.run(
        [sys.executable, GENERATOR, "--out-dir", str(out_dir), *extra],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )


def parse_caf(path):
    """Parse a mono lpcm CAF written by the generator. Returns a dict of fields."""
    blob = Path(path).read_bytes()
    magic, version, flags = struct.unpack(">4sHH", blob[:8])
    chunks = {}
    offset = 8
    while offset < len(blob):
        kind, size = struct.unpack(">4sq", blob[offset : offset + 12])
        body = blob[offset + 12 : offset + 12 + size]
        assert len(body) == size, f"{kind!r} chunk is truncated"
        chunks[kind] = body
        offset += 12 + size
    rate, fmt, fmt_flags, bytes_per_packet, frames_per_packet, channels, bits = struct.unpack(
        ">d4sIIIII", chunks[b"desc"]
    )
    data = chunks[b"data"]
    edit_count = struct.unpack(">I", data[:4])[0]
    pcm = data[4:]
    frames = len(pcm) // (bits // 8 * channels)
    return {
        "magic": magic,
        "version": version,
        "file_flags": flags,
        "rate": rate,
        "format": fmt,
        "format_flags": fmt_flags,
        "bytes_per_packet": bytes_per_packet,
        "frames_per_packet": frames_per_packet,
        "channels": channels,
        "bits": bits,
        "edit_count": edit_count,
        "pcm": pcm,
        "frames": frames,
        "duration": frames / rate,
        "order": ("<" if fmt_flags & 0x2 else ">"),
    }


def samples_of(info):
    return struct.unpack(f"{info['order']}{info['frames']}h", info["pcm"])


class GenerateTonesTests(unittest.TestCase):
    def test_regenerated_files_are_byte_for_byte_identical_to_committed(self):
        with tempfile.TemporaryDirectory() as tmp:
            result = generate(tmp)
            self.assertEqual(result.returncode, 0, result.stderr)
            produced = sorted(p.name for p in Path(tmp).iterdir())
            self.assertEqual(produced, sorted(f"{i}.caf" for i in TONE_IDS))
            for tone_id in TONE_IDS:
                name = f"{tone_id}.caf"
                with self.subTest(tone=tone_id):
                    self.assertEqual(sha256(Path(tmp) / name), sha256(SOUNDS_DIR / name))

    def test_generation_is_deterministic(self):
        with tempfile.TemporaryDirectory() as first, tempfile.TemporaryDirectory() as second:
            generate(first, "--duration", "3")
            generate(second, "--duration", "3")
            for tone_id in TONE_IDS:
                name = f"{tone_id}.caf"
                self.assertEqual(sha256(Path(first) / name), sha256(Path(second) / name))

    def test_committed_files_are_mono_16_bit_lpcm_at_22050_hz_and_short_enough(self):
        for tone_id in TONE_IDS:
            with self.subTest(tone=tone_id):
                path = SOUNDS_DIR / f"{tone_id}.caf"
                self.assertEqual(path.read_bytes()[:4], b"caff")
                info = parse_caf(path)
                self.assertEqual(info["magic"], b"caff")
                self.assertEqual(info["version"], 1)
                self.assertEqual(info["file_flags"], 0)
                self.assertEqual(info["format"], b"lpcm")
                self.assertEqual(info["rate"], 22050.0)
                self.assertEqual(info["channels"], 1)
                self.assertEqual(info["bits"], 16)
                self.assertEqual(info["bytes_per_packet"], 2)
                self.assertEqual(info["frames_per_packet"], 1)
                self.assertEqual(info["edit_count"], 0)
                self.assertGreater(info["duration"], 0)
                self.assertLessEqual(info["duration"], MAX_SECONDS)

    def test_little_endian_changes_byte_order_but_not_duration(self):
        with tempfile.TemporaryDirectory() as big, tempfile.TemporaryDirectory() as little:
            generate(big, "--only", "crisp_chime", "--duration", "2")
            result = generate(little, "--only", "crisp_chime", "--duration", "2", "--endianness", "little")
            self.assertEqual(result.returncode, 0, result.stderr)
            big_info = parse_caf(Path(big) / "crisp_chime.caf")
            little_info = parse_caf(Path(little) / "crisp_chime.caf")
            self.assertEqual(big_info["format_flags"], 0)
            self.assertEqual(little_info["format_flags"], 2)
            self.assertNotEqual(big_info["pcm"], little_info["pcm"])
            self.assertEqual(big_info["duration"], little_info["duration"])
            self.assertEqual(samples_of(big_info), samples_of(little_info))

    def test_only_writes_just_the_requested_tones(self):
        with tempfile.TemporaryDirectory() as tmp:
            result = generate(tmp, "--only", "soft_bell", "--only", "rising_tone", "--duration", "1")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(
                sorted(p.name for p in Path(tmp).iterdir()), ["rising_tone.caf", "soft_bell.caf"]
            )

    def test_unknown_only_id_is_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            result = generate(tmp, "--only", "nope")
            self.assertEqual(result.returncode, 2)
            self.assertEqual(list(Path(tmp).iterdir()), [])

    def test_duration_above_25_seconds_needs_allow_long(self):
        with tempfile.TemporaryDirectory() as tmp:
            refused = generate(tmp, "--only", "crisp_chime", "--duration", "26")
            self.assertEqual(refused.returncode, 2)
            self.assertIn("--allow-long", refused.stderr)
            self.assertEqual(list(Path(tmp).iterdir()), [])
            allowed = generate(tmp, "--only", "crisp_chime", "--duration", "26", "--allow-long")
            self.assertEqual(allowed.returncode, 0, allowed.stderr)
            self.assertAlmostEqual(parse_caf(Path(tmp) / "crisp_chime.caf")["duration"], 26.0)

    def test_non_positive_or_non_finite_duration_is_rejected(self):
        for bad in ("0", "-3", "nan", "inf"):
            with self.subTest(duration=bad), tempfile.TemporaryDirectory() as tmp:
                result = generate(tmp, "--only", "crisp_chime", "--duration", bad)
                self.assertEqual(result.returncode, 2, result.stderr)

    def test_manifest_lists_exactly_the_generated_tones(self):
        manifest = json.loads((SOUNDS_DIR / "sounds.json").read_text())
        ids = [s["id"] for s in manifest["sounds"]]
        self.assertEqual(ids, TONE_IDS)
        for sound in manifest["sounds"]:
            self.assertEqual(sound["file"], f"{sound['id']}.caf")
            self.assertEqual(sound["kind"], "tone")
            self.assertEqual(sound["license"], "CC0-1.0")

    def test_committed_manifest_passes_the_checker(self):
        result = subprocess.run(
            [sys.executable, "scripts/check_sounds.py"], cwd=ROOT, capture_output=True, text=True
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("sounds.json OK: 4 sounds", result.stdout)


class ToneShapeTests(unittest.TestCase):
    """The voices match the plan: peak levels, repetition and the rising tone."""

    @classmethod
    def setUpClass(cls):
        cls.info = {t: parse_caf(SOUNDS_DIR / f"{t}.caf") for t in TONE_IDS}
        cls.samples = {t: samples_of(i) for t, i in cls.info.items()}

    def peak(self, tone_id):
        return max(abs(v) for v in self.samples[tone_id]) / 32767.0

    def test_peak_amplitudes(self):
        self.assertAlmostEqual(self.peak("crisp_chime"), 0.8, delta=0.01)
        self.assertAlmostEqual(self.peak("soft_bell"), 0.6, delta=0.01)
        self.assertLessEqual(self.peak("bright_birdsong"), 0.8 + 0.01)
        self.assertGreater(self.peak("bright_birdsong"), 0.3)
        self.assertAlmostEqual(self.peak("rising_tone"), 0.8, delta=0.02)

    def rms(self, tone_id, start_s, end_s):
        rate = int(self.info[tone_id]["rate"])
        chunk = self.samples[tone_id][int(start_s * rate) : int(end_s * rate)]
        return math.sqrt(sum(v * v for v in chunk) / len(chunk)) / 32767.0

    def test_rising_tone_gets_louder_across_the_file(self):
        self.assertLess(self.rms("rising_tone", 0, 1), self.rms("rising_tone", 9, 10))
        self.assertLess(self.rms("rising_tone", 9, 10), self.rms("rising_tone", 18, 19))

    def zero_crossings(self, tone_id, start_s, end_s):
        rate = int(self.info[tone_id]["rate"])
        chunk = self.samples[tone_id][int(start_s * rate) : int(end_s * rate)]
        return sum(1 for a, b in zip(chunk, chunk[1:]) if (a < 0) != (b < 0))

    def test_rising_tone_pitch_rises_from_about_440_to_about_880_hz(self):
        start = self.zero_crossings("rising_tone", 0, 1) / 2.0  # cycles per second
        end = self.zero_crossings("rising_tone", 18, 19) / 2.0
        self.assertAlmostEqual(start, 440 + 440 * 0.5 / 20, delta=15)
        self.assertAlmostEqual(end, 440 + 440 * 18.5 / 20, delta=15)

    def test_repeating_tones_repeat_on_their_period(self):
        # Overlap-add means each strike lands on an already ringing tail, so compare
        # the second and third periods, after the pattern has settled.
        rate = 22050
        for tone_id, period in (("crisp_chime", 1.0), ("bright_birdsong", 1.5), ("soft_bell", 2.0)):
            with self.subTest(tone=tone_id):
                step = int(period * rate)
                start = 3 * step
                first = self.samples[tone_id][start : start + step // 2]
                second = self.samples[tone_id][start + step : start + step + step // 2]
                difference = sum(abs(a - b) for a, b in zip(first, second)) / len(first)
                self.assertLess(difference / 32767.0, 0.02)

    def test_files_do_not_end_or_start_on_a_click(self):
        for tone_id in TONE_IDS:
            with self.subTest(tone=tone_id):
                samples = self.samples[tone_id]
                self.assertLess(abs(samples[0]) / 32767.0, 0.05)
                self.assertLess(abs(samples[-1]) / 32767.0, 0.01)


if __name__ == "__main__":
    unittest.main()
