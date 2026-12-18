#!/usr/bin/env python3
"""Generate the interim Birdi app icon (1024 x 1024, 8-bit RGB, no alpha).

App Store Connect rejects icons with an alpha channel, so this writes PNG color type 2.
Design: a vertical dawn gradient (deep blue at the top, warm orange at the bottom) with a
soft yellow sun disc centered in the lower third. Replaced by the mascot art in Phase 6.

Standard library only (zlib, struct). Usage: python3 scripts/generate_app_icon.py [output.png]
"""
import math
import struct
import sys
import zlib
from pathlib import Path

SIZE = 1024
DEFAULT_OUT = (
    Path(__file__).resolve().parent.parent
    / "Birdi/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
)

TOP = (24, 42, 110)
BOTTOM = (255, 150, 60)
SUN = (255, 224, 110)
SUN_CENTER = (SIZE / 2, SIZE * 5 / 6)
SUN_RADIUS = SIZE * 0.14
SUN_FEATHER = SIZE * 0.04


def lerp(a, b, t):
    return a + (b - a) * t


def pixel(x, y):
    t = y / (SIZE - 1)
    base = tuple(lerp(TOP[i], BOTTOM[i], t) for i in range(3))
    d = math.hypot(x - SUN_CENTER[0], y - SUN_CENTER[1])
    if d <= SUN_RADIUS - SUN_FEATHER:
        k = 1.0
    elif d >= SUN_RADIUS + SUN_FEATHER:
        k = 0.0
    else:
        k = 1.0 - (d - (SUN_RADIUS - SUN_FEATHER)) / (2 * SUN_FEATHER)
    return tuple(int(round(lerp(base[i], SUN[i], k))) for i in range(3))


def chunk(tag, data):
    body = tag + data
    return struct.pack(">I", len(data)) + body + struct.pack(">I", zlib.crc32(body) & 0xFFFFFFFF)


def build_png():
    rows = bytearray()
    for y in range(SIZE):
        rows.append(0)  # filter type 0 (none)
        for x in range(SIZE):
            rows.extend(pixel(x, y))
    header = struct.pack(">IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)  # 8-bit, color type 2 = RGB
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", header)
        + chunk(b"IDAT", zlib.compress(bytes(rows), 9))
        + chunk(b"IEND", b"")
    )


def main():
    out = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_OUT
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(build_png())
    print(f"wrote {out}")


if __name__ == "__main__":
    main()
