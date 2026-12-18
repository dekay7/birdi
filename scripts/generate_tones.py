#!/usr/bin/env python3
"""Generate Birdi's placeholder alarm tones as CAF files (D-06).

Python 3 standard library only, no randomness, no network: running it twice
produces byte-identical files. The tones are original synthesized audio released
as CC0-1.0 (see Birdi/Resources/Sounds/sounds.json).

CAF layout: `caff` file header (version 1, flags 0), a `desc` chunk describing
linear PCM, then a `data` chunk that starts with a 4-byte edit count followed by
the samples. Defaults are 22050 Hz, mono, 16-bit, big-endian; `--endianness little`
sets the little-endian format flag and byte order, in case the on-device spike
(FND-07) shows AlarmKit wants that.

`--spike` writes the four variants the AlarmKit Lab rings on a device (FND-07): the
crisp_chime voice as a big-endian CAF at 20 s, a little-endian CAF at 20 s, a big-endian
CAF at 45 s (past the community-reported 30 s cap, so the 20 s and 45 s files bracket
it), and a 16-bit little-endian PCM WAV at 20 s. The fixed set ignores the other flags.

Exact float results can differ in the last bit between platforms' math libraries.
The committed files were generated on Linux with CPython; the reproducibility test
runs there.
"""

import argparse
import io
import math
import struct
import sys
import wave
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUT_DIR = REPO_ROOT / "Birdi" / "Resources" / "Sounds"

SAMPLE_RATE = 22050
BIT_DEPTH = 16
CHANNELS = 1
DEFAULT_DURATION = 20.0
# AlarmKit's tone length cap is community-reported as 30 s and unconfirmed (RESEARCH
# Pitfall 4). Stay under it unless the caller opts in.
MAX_DURATION = 25.0
FADE_OUT_SECONDS = 0.1

CAF_LITTLE_ENDIAN_FLAG = 0x2  # kCAFLinearPCMFormatFlagIsLittleEndian

# Spike variants for the AlarmKit Lab (FND-07): (file name, seconds, CAF byte order).
SPIKE_VOICE = "crisp_chime"
SPIKE_CAF_VARIANTS = (
    ("spike_be_20s.caf", 20.0, "big"),
    ("spike_le_20s.caf", 20.0, "little"),
    ("spike_be_45s.caf", 45.0, "big"),
)
SPIKE_WAV_VARIANT = ("spike_pcm_20s.wav", 20.0)
SPIKE_FILE_NAMES = tuple(name for name, _, _ in SPIKE_CAF_VARIANTS) + (SPIKE_WAV_VARIANT[0],)


# ---------------------------------------------------------------------------
# CAF writer
# ---------------------------------------------------------------------------


def caf_bytes(samples, rate=SAMPLE_RATE, endianness="big"):
    """Serialize int16 `samples` as a mono 16-bit linear PCM CAF file."""
    if endianness not in ("big", "little"):
        raise ValueError("endianness must be 'big' or 'little'")
    flags = CAF_LITTLE_ENDIAN_FLAG if endianness == "little" else 0
    sample_format = ("<" if endianness == "little" else ">") + f"{len(samples)}h"

    header = struct.pack(">4sHH", b"caff", 1, 0)
    desc_body = struct.pack(
        ">d4sIIIII", float(rate), b"lpcm", flags, 2, 1, CHANNELS, BIT_DEPTH
    )
    desc = struct.pack(">4sq", b"desc", len(desc_body)) + desc_body
    data_body = struct.pack(">I", 0) + struct.pack(sample_format, *samples)
    data = struct.pack(">4sq", b"data", len(data_body)) + data_body
    return header + desc + data


def wav_bytes(samples, rate=SAMPLE_RATE):
    """Serialize int16 `samples` as a mono 16-bit little-endian PCM WAV file (stdlib `wave`)."""
    buffer = io.BytesIO()
    with wave.open(buffer, "wb") as writer:
        writer.setnchannels(CHANNELS)
        writer.setsampwidth(BIT_DEPTH // 8)
        writer.setframerate(rate)
        writer.writeframes(struct.pack(f"<{len(samples)}h", *samples))
    return buffer.getvalue()


# ---------------------------------------------------------------------------
# Synthesis helpers. All voices work on lists of floats in [-1, 1].
# ---------------------------------------------------------------------------


def silence(count):
    return [0.0] * count


def overlap_add(target, strike, start):
    """Add `strike` into `target` beginning at index `start`, clipped at the end."""
    end = min(len(target), start + len(strike))
    for index in range(start, end):
        target[index] += strike[index - start]


def normalize(samples, peak):
    """Scale so the largest absolute sample equals `peak`."""
    largest = max((abs(v) for v in samples), default=0.0)
    if largest == 0.0:
        return samples
    scale = peak / largest
    return [v * scale for v in samples]


def fade_out(samples, rate, seconds=FADE_OUT_SECONDS):
    """Linear fade over the last `seconds`, so the file never ends on a click."""
    count = min(len(samples), int(seconds * rate))
    for offset in range(count):
        samples[len(samples) - count + offset] *= 1.0 - (offset + 1) / count
    return samples


def decaying_sine(freq, rate, length_seconds, tau, attack=0.005):
    """A sine with a short linear attack and exponential decay (time constant `tau`)."""
    count = int(length_seconds * rate)
    attack_samples = max(1, int(attack * rate))
    out = []
    for index in range(count):
        t = index / rate
        envelope = math.exp(-t / tau)
        if index < attack_samples:
            envelope *= index / attack_samples
        out.append(envelope * math.sin(2.0 * math.pi * freq * t))
    return out


# ---------------------------------------------------------------------------
# Voices. Each takes (total_samples, rate) and returns floats in [-1, 1].
# ---------------------------------------------------------------------------


def voice_crisp_chime(total, rate):
    """Bright two-note sine chime with exponential decay, repeating every 1.0 s. Peak 0.8."""
    period = 1.0
    low_note = decaying_sine(880.0, rate, 0.9, tau=0.12)
    high_note = decaying_sine(1318.51, rate, 0.7, tau=0.12)
    out = silence(total)
    strike = 0
    while int(strike * period * rate) < total:
        base = int(strike * period * rate)
        overlap_add(out, low_note, base)
        overlap_add(out, high_note, base + int(0.18 * rate))
        strike += 1
    return normalize(out, 0.8)


# (start s, length s, start Hz, end Hz, level) for the chirps of one birdsong phrase.
BIRDSONG_PHRASE = (
    (0.00, 0.09, 2200.0, 3600.0, 1.0),
    (0.14, 0.09, 2600.0, 4200.0, 0.9),
    (0.28, 0.07, 3000.0, 4800.0, 0.8),
    (0.42, 0.12, 2400.0, 5000.0, 1.0),
    (0.62, 0.06, 3200.0, 4600.0, 0.7),
    (0.72, 0.06, 3200.0, 4600.0, 0.7),
)


def chirp(rate, length_seconds, start_hz, end_hz, level):
    """Upward linear frequency sweep under a smooth sine-shaped envelope."""
    count = int(length_seconds * rate)
    sweep = (end_hz - start_hz) / (2.0 * length_seconds)
    out = []
    for index in range(count):
        t = index / rate
        phase = 2.0 * math.pi * (start_hz * t + sweep * t * t)
        out.append(level * math.sin(math.pi * t / length_seconds) * math.sin(phase))
    return out


def voice_bright_birdsong(total, rate):
    """Short upward chirps between 2 and 5 kHz in bird-like phrases, every 1.5 s. Peak 0.7."""
    period = 1.5
    phrase = silence(int(0.85 * rate))
    for start, length, start_hz, end_hz, level in BIRDSONG_PHRASE:
        overlap_add(phrase, chirp(rate, length, start_hz, end_hz, level), int(start * rate))
    out = silence(total)
    strike = 0
    while int(strike * period * rate) < total:
        overlap_add(out, phrase, int(strike * period * rate))
        strike += 1
    return normalize(out, 0.7)


# (frequency ratio, level, decay time constant s) for the bell partials.
BELL_PARTIALS = ((1.0, 1.0, 1.4), (2.76, 0.5, 0.8), (5.4, 0.25, 0.4))
BELL_FUNDAMENTAL_HZ = 523.25


def voice_soft_bell(total, rate):
    """Bell partials at ratios 1, 2.76 and 5.4 with long decay, struck every 2 s. Peak 0.6."""
    period = 2.0
    ring_seconds = 6.0
    bell = silence(int(ring_seconds * rate))
    for ratio, level, tau in BELL_PARTIALS:
        partial = decaying_sine(BELL_FUNDAMENTAL_HZ * ratio, rate, ring_seconds, tau, attack=0.003)
        overlap_add(bell, [level * v for v in partial], 0)
    out = silence(total)
    strike = 0
    while int(strike * period * rate) < total:
        overlap_add(out, bell, int(strike * period * rate))
        strike += 1
    return normalize(out, 0.6)


def voice_rising_tone(total, rate):
    """Pitch rises 440 to 880 Hz and level rises 0.2 to 0.8 across the file."""
    out = []
    for index in range(total):
        progress = index / total
        t = index / rate
        length = total / rate
        phase = 2.0 * math.pi * (440.0 * t + 220.0 * t * t / length)
        out.append((0.2 + 0.6 * progress) * math.sin(phase))
    return out


VOICES = {
    "crisp_chime": voice_crisp_chime,
    "bright_birdsong": voice_bright_birdsong,
    "soft_bell": voice_soft_bell,
    "rising_tone": voice_rising_tone,
}


def render(voice_id, duration, rate=SAMPLE_RATE):
    """Synthesize one voice to int16 samples."""
    total = int(round(duration * rate))
    floats = fade_out(VOICES[voice_id](total, rate), rate)
    return [max(-32768, min(32767, int(round(v * 32767.0)))) for v in floats]


def write_spike_files(out_dir):
    """Write the four AlarmKit Lab spike files. Returns the paths written.

    The 45 s file skips the 25 s guard on purpose: its job is to sit above the reported 30 s cap.
    Every file uses the same crisp_chime voice, so the files differ only in format and length.
    """
    out_dir = Path(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    rendered = {}

    def samples_for(seconds):
        if seconds not in rendered:
            rendered[seconds] = render(SPIKE_VOICE, seconds)
        return rendered[seconds]

    written = []
    for name, seconds, endianness in SPIKE_CAF_VARIANTS:
        target = out_dir / name
        target.write_bytes(caf_bytes(samples_for(seconds), endianness=endianness))
        written.append(target)
    wav_name, wav_seconds = SPIKE_WAV_VARIANT
    target = out_dir / wav_name
    target.write_bytes(wav_bytes(samples_for(wav_seconds)))
    written.append(target)
    return written


# ---------------------------------------------------------------------------
# CLI
# ---------------------------------------------------------------------------


def build_parser():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=DEFAULT_OUT_DIR,
        help="where to write the .caf files (default: Birdi/Resources/Sounds)",
    )
    parser.add_argument(
        "--only",
        action="append",
        choices=sorted(VOICES),
        metavar="ID",
        help=f"generate only this tone id; repeatable. Known: {', '.join(sorted(VOICES))}",
    )
    parser.add_argument(
        "--duration",
        type=float,
        default=DEFAULT_DURATION,
        help=f"seconds per tone (default {DEFAULT_DURATION:g}, above {MAX_DURATION:g} needs --allow-long)",
    )
    parser.add_argument(
        "--allow-long",
        action="store_true",
        help=f"allow --duration above {MAX_DURATION:g} s",
    )
    parser.add_argument(
        "--endianness",
        choices=("big", "little"),
        default="big",
        help="sample byte order and CAF format flag (default big)",
    )
    parser.add_argument(
        "--spike",
        action="store_true",
        help="write the four AlarmKit Lab spike files (FND-07) instead of the tones; takes no other options",
    )
    return parser


def main(argv=None):
    parser = build_parser()
    args = parser.parse_args(argv)

    if args.spike:
        if args.only or args.allow_long or args.endianness != "big" or args.duration != DEFAULT_DURATION:
            parser.error("--spike writes a fixed set of files and cannot be combined with other options")
        for target in write_spike_files(args.out_dir):
            print(f"wrote {target}")
        return 0

    if not math.isfinite(args.duration) or args.duration <= 0:
        parser.error("--duration must be a positive number of seconds")
    if args.duration > MAX_DURATION and not args.allow_long:
        parser.error(
            f"--duration {args.duration:g} is above {MAX_DURATION:g} s; "
            "AlarmKit's tone length cap is unconfirmed (about 30 s reported), "
            "pass --allow-long to override"
        )

    voice_ids = sorted(set(args.only)) if args.only else sorted(VOICES)
    args.out_dir.mkdir(parents=True, exist_ok=True)
    for voice_id in voice_ids:
        samples = render(voice_id, args.duration)
        target = args.out_dir / f"{voice_id}.caf"
        target.write_bytes(caf_bytes(samples, endianness=args.endianness))
        print(f"wrote {target} ({len(samples) / SAMPLE_RATE:g} s, {args.endianness}-endian)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
