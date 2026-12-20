"""Tests for scripts/make_sounds.py (D-17). Python stdlib plus ffmpeg/ffprobe on the PATH.

The tests that run ffmpeg are skipped when ffmpeg or ffprobe is missing (CI may lack them).
make_sounds is imported inside the tests, not at module level, so a missing module fails the
tests one by one instead of breaking test discovery.
"""

import importlib
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MAKER = "scripts/make_sounds.py"
sys.path.insert(0, str(ROOT / "scripts"))

HAS_FFMPEG = shutil.which("ffmpeg") is not None and shutil.which("ffprobe") is not None


def make_sounds():
    return importlib.import_module("make_sounds")


def run_maker(*args):
    result = subprocess.run(
        [sys.executable, MAKER, *args],
        cwd=ROOT,
        capture_output=True,
        text=True,
    )
    return result.returncode, result.stdout + result.stderr


def run_ffmpeg(*args):
    subprocess.run(
        ["ffmpeg", "-v", "error", "-y", *args],
        check=True,
        capture_output=True,
    )


class LoopFilterGraphTests(unittest.TestCase):
    def test_graph_trims_body_tail_and_head_from_the_requested_window(self):
        graph = make_sounds().loop_filter_graph(5, 70, 2, -3.0)
        self.assertIn("atrim=start=7:end=75", graph)  # body: start+crossfade to start+length
        self.assertIn("atrim=start=75:end=77", graph)  # tail: start+length for one crossfade
        self.assertIn("atrim=start=5:end=7", graph)  # head: start for one crossfade

    def test_graph_fades_the_tail_out_and_the_head_in_over_the_crossfade(self):
        graph = make_sounds().loop_filter_graph(5, 70, 2, -3.0)
        self.assertIn("afade=t=out:st=0:d=2", graph)
        self.assertIn("afade=t=in:st=0:d=2", graph)

    def test_graph_mixes_tail_and_head_without_normalizing_then_concatenates(self):
        graph = make_sounds().loop_filter_graph(5, 70, 2, -3.0)
        self.assertIn("amix=inputs=2:normalize=0", graph)
        self.assertIn("concat=n=2:v=0:a=1", graph)
        self.assertLess(graph.index("amix"), graph.index("concat"))

    def test_graph_applies_one_static_gain(self):
        graph = make_sounds().loop_filter_graph(5, 70, 2, -3.0)
        self.assertEqual(graph.count("volume=-3dB"), 1, graph)


@unittest.skipUnless(HAS_FFMPEG, "ffmpeg and ffprobe are not installed")
class LoopCommandTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.dir = Path(self._tmp.name)
        self.out = self.dir / "out"
        self.out.mkdir()

    def sine(self, seconds, name="source.wav"):
        path = self.dir / name
        run_ffmpeg("-f", "lavfi", "-i", f"sine=frequency=440:sample_rate=44100:duration={seconds}", str(path))
        return path

    def test_a_100_second_sine_becomes_a_70_second_m4a_loop(self):
        source = self.sine(100)
        code, out = run_maker(
            "loop", "--in", str(source), "--id", "gentle_birds", "--out-dir", str(self.out),
            "--start", "5", "--length", "70", "--crossfade", "2",
        )
        self.assertEqual(code, 0, out)
        produced = self.out / "gentle_birds.m4a"
        self.assertTrue(produced.is_file(), out)
        import check_sounds

        self.assertAlmostEqual(check_sounds.mp4_duration_seconds(produced), 70, delta=1)
        self.assertEqual([p.name for p in self.out.iterdir()], ["gentle_birds.m4a"])

    def test_a_source_shorter_than_start_plus_length_plus_crossfade_is_refused(self):
        source = self.sine(60)
        code, out = run_maker(
            "loop", "--in", str(source), "--id", "gentle_birds", "--out-dir", str(self.out),
            "--start", "5", "--length", "70", "--crossfade", "2",
        )
        self.assertNotEqual(code, 0, out)
        self.assertIn("make_sounds: refused", out)
        self.assertNotIn("Traceback", out)
        self.assertEqual(list(self.out.iterdir()), [])

    def test_an_input_with_a_video_stream_only_is_refused(self):
        video = self.dir / "clip.mp4"
        run_ffmpeg("-f", "lavfi", "-i", "color=c=black:s=64x64:r=2:d=100", "-c:v", "mpeg4", str(video))
        code, out = run_maker(
            "loop", "--in", str(video), "--id", "gentle_birds", "--out-dir", str(self.out),
            "--start", "0", "--length", "70", "--crossfade", "2",
        )
        self.assertNotEqual(code, 0, out)
        self.assertIn("make_sounds: refused", out)
        self.assertNotIn("Traceback", out)
        self.assertEqual(list(self.out.iterdir()), [])

    def test_a_container_outside_the_allow_list_is_refused(self):
        source = self.dir / "source.mkv"
        run_ffmpeg("-f", "lavfi", "-i", "sine=frequency=440:sample_rate=44100:duration=100", str(source))
        code, out = run_maker(
            "loop", "--in", str(source), "--id", "gentle_birds", "--out-dir", str(self.out),
            "--start", "0", "--length", "70", "--crossfade", "2",
        )
        self.assertNotEqual(code, 0, out)
        self.assertIn("make_sounds: refused", out)
        self.assertNotIn("Traceback", out)
        self.assertEqual(list(self.out.iterdir()), [])

    def test_an_id_that_could_leave_the_output_directory_is_refused(self):
        source = self.sine(100)
        for bad in ("../escape", "Gentle", "a/b", "a.b", ""):
            with self.subTest(id=bad):
                code, out = run_maker(
                    "loop", "--in", str(source), "--id", bad, "--out-dir", str(self.out),
                    "--start", "0", "--length", "70", "--crossfade", "2",
                )
                self.assertNotEqual(code, 0, out)
                self.assertIn("make_sounds: refused", out)
                self.assertNotIn("Traceback", out)
        self.assertEqual(list(self.out.iterdir()), [])
        self.assertEqual(list(self.dir.glob("escape*")), [])

    def test_a_missing_input_file_is_refused(self):
        code, out = run_maker(
            "loop", "--in", str(self.dir / "nope.wav"), "--id", "gentle_birds", "--out-dir", str(self.out),
        )
        self.assertNotEqual(code, 0, out)
        self.assertIn("make_sounds: refused", out)
        self.assertNotIn("Traceback", out)

    def test_a_length_outside_60_to_180_seconds_is_refused_before_encoding(self):
        source = self.sine(100)
        for length in ("30", "200"):
            with self.subTest(length=length):
                code, out = run_maker(
                    "loop", "--in", str(source), "--id", "gentle_birds", "--out-dir", str(self.out),
                    "--length", length, "--crossfade", "2",
                )
                self.assertNotEqual(code, 0, out)
                self.assertIn("make_sounds: refused", out)
                self.assertNotIn("Traceback", out)
        self.assertEqual(list(self.out.iterdir()), [])


if __name__ == "__main__":
    unittest.main()
