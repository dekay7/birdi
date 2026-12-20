#!/usr/bin/env python3
"""Turn one downloaded recording into a seamless pre-alarm loop for Birdi (D-17).

    python3 scripts/make_sounds.py loop --in ~/Downloads/birdi-sounds/gentle_birds.wav \\
        --id gentle_birds --out-dir /tmp/birdi-loops --start 12 --length 90

The result is `<id>.m4a`: AAC 96 kb/s, 44100 Hz, stereo, with the end crossfaded into the
start so the loop point cannot be heard, and one static gain toward a target loudness so
every loop plays at a similar level. The tool only writes `<id>.m4a` into --out-dir. It does
not touch Birdi/Resources/Sounds or sounds.json; copying the file in and listing it with
author, source URL and license is a separate, reviewed step.

Downloaded originals are untrusted input (T-02-07). They must live in a folder outside the
repo and are never committed. Before any decode this tool asks ffprobe what the file is and
refuses it unless it is a single-audio-stream file in an allowed container. ffmpeg and
ffprobe always run from argument lists (never a shell string), with only the `file` protocol
enabled, so a crafted file name or playlist cannot reach the network or another file.

Needs the ffmpeg and ffprobe programs on the PATH. Python standard library only.

Exit codes: 0 done, 1 refused or failed, 2 bad command line.
"""

import argparse
import json
import math
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from check_sounds import LOOP_MAX_SECONDS, LOOP_MIN_SECONDS, is_bare_file_name, mp4_duration_seconds

# ffprobe format names that may be decoded. A format name is a comma separated list, and
# the MP4 family reports one name for all of mov, mp4, m4a, 3gp, 3g2 and mj2.
ALLOWED_FORMATS = frozenset({"wav", "flac", "mp3", "ogg", "aiff", "mov", "mp4", "m4a"})
ID_PATTERN = re.compile(r"[a-z0-9_]+")

DEFAULT_START = 0.0
DEFAULT_LENGTH = 90.0
DEFAULT_CROSSFADE = 4.0
DEFAULT_TARGET_LUFS = -20.0
# A static gain beyond this means the source is nearly silent or already clipping; look at it by ear.
MAX_GAIN_DB = 30.0
# Samples above this peak are limited, so a positive gain cannot clip the AAC encode.
PEAK_LIMIT = 0.97
PROBE_TIMEOUT_SECONDS = 60
ENCODE_TIMEOUT_SECONDS = 900

AUDIO_BITRATE = "96k"
AUDIO_RATE = "44100"
AUDIO_CHANNELS = "2"


class Refused(Exception):
    """The input or an option is not acceptable. The message is shown to the user."""


# ---------------------------------------------------------------------------
# ffmpeg and ffprobe
# ---------------------------------------------------------------------------


def run_tool(arguments, timeout):
    """Run ffmpeg or ffprobe from an argument list. Returns the CompletedProcess."""
    program = arguments[0]
    if shutil.which(program) is None:
        raise Refused(f"{program} is not installed or not on the PATH")
    try:
        return subprocess.run(
            arguments,
            stdin=subprocess.DEVNULL,
            capture_output=True,
            text=True,
            errors="replace",
            timeout=timeout,
        )
    except subprocess.TimeoutExpired:
        raise Refused(f"{program} took longer than {timeout} seconds") from None


def probe_input(path):
    """Ask ffprobe what `path` is. Returns {"format", "duration", "audio_streams", "streams"}.

    Raises Refused unless the file is in an allowed container and holds exactly one audio
    stream. Nothing is decoded here: ffprobe only reads headers.
    """
    path = Path(path)
    if not path.is_file():
        raise Refused(f"input file '{path}' does not exist")
    result = run_tool(
        [
            "ffprobe", "-v", "error", "-protocol_whitelist", "file",
            "-print_format", "json", "-show_format", "-show_streams",
            str(path.resolve()),
        ],
        PROBE_TIMEOUT_SECONDS,
    )
    if result.returncode != 0:
        raise Refused(f"ffprobe cannot read '{path.name}': {result.stderr.strip() or 'unknown error'}")
    try:
        info = json.loads(result.stdout)
    except json.JSONDecodeError:
        raise Refused(f"ffprobe gave no usable answer for '{path.name}'") from None

    format_info = info.get("format") or {}
    names = set(str(format_info.get("format_name", "")).split(","))
    if not names & ALLOWED_FORMATS:
        raise Refused(
            f"container '{format_info.get('format_name')}' is not allowed "
            f"(allowed: {', '.join(sorted(ALLOWED_FORMATS))})"
        )
    streams = info.get("streams") or []
    audio = [stream for stream in streams if stream.get("codec_type") == "audio"]
    if len(audio) != 1:
        raise Refused(f"expected exactly one audio stream, found {len(audio)}")
    try:
        duration = float(format_info.get("duration"))
    except (TypeError, ValueError):
        raise Refused("the file does not report a duration") from None
    if not math.isfinite(duration) or duration <= 0:
        raise Refused("the file reports an unusable duration")
    return {
        "format": format_info.get("format_name"),
        "duration": duration,
        "audio_streams": len(audio),
        "streams": streams,
    }


def seconds_text(value):
    """A number for an ffmpeg option or filter: no trailing zeros, never scientific notation."""
    return f"{value:.6f}".rstrip("0").rstrip(".") or "0"


def loop_filter_graph(start, length, crossfade, gain_db):
    """The ffmpeg filter graph for a seamless loop of `length` seconds (D-17).

    The output is the body, source[start+crossfade : start+length], followed by a seam that
    mixes the fading-out tail, source[start+length : start+length+crossfade], with the
    fading-in head, source[start : start+crossfade]. The seam ends exactly where the body
    begins in the source, so when the player wraps from the last sample to the first, the
    audio carries on without a step. The two fades use quarter-sine curves, which keep the
    power level steady for uncorrelated material such as rain. `normalize=0` stops amix from
    halving the level. One static gain is applied before the cuts and a peak limiter after
    them, so a positive gain cannot clip.
    """
    body_start = start + crossfade
    body_end = start + length
    tail_end = body_end + crossfade
    head_end = start + crossfade
    fade = seconds_text(crossfade)
    return (
        f"[0:a]volume={seconds_text(gain_db)}dB,asplit=3[a1][a2][a3];"
        f"[a1]atrim=start={seconds_text(body_start)}:end={seconds_text(body_end)},asetpts=PTS-STARTPTS[body];"
        f"[a2]atrim=start={seconds_text(body_end)}:end={seconds_text(tail_end)},asetpts=PTS-STARTPTS,"
        f"afade=t=out:st=0:d={fade}:curve=qsin[tail];"
        f"[a3]atrim=start={seconds_text(start)}:end={seconds_text(head_end)},asetpts=PTS-STARTPTS,"
        f"afade=t=in:st=0:d={fade}:curve=qsin[head];"
        "[tail][head]amix=inputs=2:normalize=0:duration=longest[seam];"
        f"[body][seam]concat=n=2:v=0:a=1,alimiter=limit={PEAK_LIMIT}[out]"
    )


INTEGRATED_LOUDNESS = re.compile(r"Integrated loudness:\s*I:\s*(-?inf|-?[0-9]+(?:\.[0-9]+)?)\s*LUFS")


def measure_lufs(path, start, region_length):
    """Integrated loudness in LUFS of one region of the file (ITU-R BS.1770 through ebur128)."""
    result = run_tool(
        [
            "ffmpeg", "-nostdin", "-hide_banner", "-nostats", "-protocol_whitelist", "file",
            "-i", str(Path(path).resolve()),
            "-vn", "-af",
            f"atrim=start={seconds_text(start)}:end={seconds_text(start + region_length)},"
            "asetpts=PTS-STARTPTS,ebur128",
            "-f", "null", "-",
        ],
        ENCODE_TIMEOUT_SECONDS,
    )
    if result.returncode != 0:
        raise Refused(f"ffmpeg could not measure loudness: {result.stderr.strip()[-300:]}")
    matches = INTEGRATED_LOUDNESS.findall(result.stderr)
    if not matches or "inf" in matches[-1]:
        raise Refused("could not measure the loudness; the chosen region is silent or unreadable")
    return float(matches[-1])


# ---------------------------------------------------------------------------
# loop subcommand
# ---------------------------------------------------------------------------


def validate_options(args):
    """Check every option before any file is read or written. Raises Refused."""
    if not ID_PATTERN.fullmatch(args.id) or not is_bare_file_name(args.id):
        raise Refused(f"id '{args.id}' must match ^[a-z0-9_]+$")
    for name in ("start", "length", "crossfade", "target_lufs"):
        if not math.isfinite(getattr(args, name)):
            raise Refused(f"--{name.replace('_', '-')} must be a finite number")
    if args.start < 0:
        raise Refused("--start must not be negative")
    if not LOOP_MIN_SECONDS <= args.length <= LOOP_MAX_SECONDS:
        raise Refused(f"--length {args.length:g} must be {LOOP_MIN_SECONDS} to {LOOP_MAX_SECONDS} seconds")
    if args.crossfade <= 0 or args.crossfade * 4 > args.length:
        raise Refused("--crossfade must be above 0 and at most a quarter of --length")
    if not -40 <= args.target_lufs <= -6:
        raise Refused("--target-lufs must be between -40 and -6")


def make_loop(args):
    """Build `<id>.m4a` in the output directory. Returns the path. Raises Refused."""
    validate_options(args)
    source = Path(args.input)
    info = probe_input(source)
    needed = args.start + args.length + args.crossfade
    if info["duration"] < needed:
        raise Refused(
            f"the source is {info['duration']:.1f} seconds long but start + length + crossfade "
            f"needs {needed:g} seconds"
        )

    measured = measure_lufs(source, args.start, args.length + args.crossfade)
    gain_db = args.target_lufs - measured
    if abs(gain_db) > MAX_GAIN_DB:
        raise Refused(
            f"the region measures {measured:.1f} LUFS, which needs {gain_db:+.1f} dB of gain "
            f"to reach {args.target_lufs:g} LUFS; pick another region or source"
        )

    graph = loop_filter_graph(args.start, args.length, args.crossfade, gain_db)
    with tempfile.TemporaryDirectory(prefix="birdi-loop-") as scratch:
        encoded = Path(scratch) / f"{args.id}.m4a"
        result = run_tool(
            [
                "ffmpeg", "-nostdin", "-v", "error", "-y", "-protocol_whitelist", "file",
                "-i", str(source.resolve()),
                "-filter_complex", graph,
                "-map", "[out]", "-map_metadata", "-1",
                "-c:a", "aac", "-b:a", AUDIO_BITRATE, "-ar", AUDIO_RATE, "-ac", AUDIO_CHANNELS,
                "-movflags", "+faststart",
                str(encoded),
            ],
            ENCODE_TIMEOUT_SECONDS,
        )
        if result.returncode != 0 or not encoded.is_file():
            raise Refused(f"ffmpeg failed: {result.stderr.strip()[-300:]}")
        try:
            seconds = mp4_duration_seconds(encoded)
        except (ValueError, OSError) as error:
            raise Refused(f"the encoded file cannot be read back: {error}") from None
        if not LOOP_MIN_SECONDS <= seconds <= LOOP_MAX_SECONDS:
            raise Refused(
                f"the encoded loop is {seconds:.2f} seconds, outside {LOOP_MIN_SECONDS} to {LOOP_MAX_SECONDS}"
            )
        out_dir = Path(args.out_dir)
        out_dir.mkdir(parents=True, exist_ok=True)
        target = out_dir / f"{args.id}.m4a"
        shutil.move(str(encoded), str(target))

    print(f"wrote {target} ({seconds:.2f} s, measured {measured:.1f} LUFS, gain {gain_db:+.1f} dB)")
    return target


def build_parser():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    commands = parser.add_subparsers(dest="command", required=True)
    loop = commands.add_parser("loop", help="make a seamless .m4a loop from one recording")
    loop.add_argument("--in", dest="input", required=True, type=Path, help="the downloaded original")
    loop.add_argument("--id", required=True, help="loop id; becomes <id>.m4a (^[a-z0-9_]+$)")
    loop.add_argument("--out-dir", required=True, type=Path, help="where <id>.m4a is written")
    loop.add_argument("--start", type=float, default=DEFAULT_START, help="seconds into the source (default 0)")
    loop.add_argument(
        "--length",
        type=float,
        default=DEFAULT_LENGTH,
        help=f"loop length in seconds, {LOOP_MIN_SECONDS} to {LOOP_MAX_SECONDS} (default {DEFAULT_LENGTH:g})",
    )
    loop.add_argument(
        "--crossfade", type=float, default=DEFAULT_CROSSFADE, help=f"seam length in seconds (default {DEFAULT_CROSSFADE:g})"
    )
    loop.add_argument(
        "--target-lufs", type=float, default=DEFAULT_TARGET_LUFS, help=f"loudness target (default {DEFAULT_TARGET_LUFS:g})"
    )
    return parser


def main(argv=None):
    args = build_parser().parse_args(argv)
    try:
        if args.command == "loop":
            make_loop(args)
    except Refused as error:
        print(f"make_sounds: refused: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
