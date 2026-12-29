#!/usr/bin/env python3
"""Converts the title picture into a Layer 2 picture (256 x 192) for intro.pas.

Usage: python3 intro_l2.py <picture> intro.l2     (needs ffmpeg)

File layout: 128 colors of 2 bytes (RRRGGGBB, 0000000B), then 49152 pixels.
Bit 7 is set in all pixels, which means: still transparent.
"""
import subprocess, sys
from collections import Counter
from intro_text import SPECTRUM, NEXT

raw = subprocess.run(
    ['ffmpeg', '-loglevel', 'error', '-i', sys.argv[1], '-vf',
     'crop=2048:1930:0:90,scale=256:192:flags=lanczos',
     '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'],
    capture_output=True, check=True).stdout

def next_color(rgb):                     # 3 bits each for red, green, blue
    c = tuple(round(v * 7 / 255) for v in rgb)
    return (4, 5, 5) if c == (5, 5, 5) else c     # otherwise the wall gets blotchy

def distance(p, q):
    return (3 * (p[0] - q[0]) ** 2 + 4 * (p[1] - q[1]) ** 2 +
            2 * (p[2] - q[2]) ** 2)

pixels = [next_color(raw[i:i + 3]) for i in range(0, len(raw), 3)]

# lettering with black outline, "Next" in the colors of the Spectrum stripes
STRIPES = ((7, 1, 1), (7, 5, 1), (3, 5, 1), (1, 3, 5))
letters = [(d, (7, 7, 6)) for d in SPECTRUM] + list(zip(NEXT, STRIPES))
for dots, _ in letters:
    for x, y in dots:
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                pixels[256 * (y + j) + x + i] = (0, 0, 0)
for dots, color in letters:
    for x, y in dots:
        pixels[256 * y + x] = color

count = Counter(pixels)
# $E3 is the color for "transparent" and must not occur
palette = [c for c, _ in count.most_common()
           if (c[0], c[1], c[2] >> 1) != (7, 0, 3)][:128]
index = {c: min(range(len(palette)), key=lambda i: distance(c, palette[i]))
         for c in count}

out = bytearray()
for r, g, b in palette + [(0, 0, 0)] * (128 - len(palette)):
    out += bytes((r << 5 | g << 2 | b >> 1, b & 1))
out += bytes(128 | index[p] for p in pixels)
open(sys.argv[2], 'wb').write(out)
print(len(count), 'colors in the picture,', len(palette), 'in the palette')
