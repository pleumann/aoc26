#!/usr/bin/env python3
"""Converts a color picture with black outlines into a Spectrum picture.

Usage: python3 intro.py <picture> intro.scr     (needs ffmpeg)

Wall and floor become black, so that they merge with the outlines. Then most
character cells are left with only two colors.
"""
import subprocess, sys
from itertools import combinations
from intro_text import SPECTRUM

K = 4                                    # source pixels per Spectrum pixel
W, H = 256 * K, 192 * K
LINE = 8                                 # outline, separate from 0 at first

raw = subprocess.run(
    ['ffmpeg', '-loglevel', 'error', '-i', sys.argv[1], '-vf',
     'crop=2048:1930:0:90,scale=%d:%d:flags=area' % (W, H),
     '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'],
    capture_output=True, check=True).stdout

# colors of the original and what they become
REF = (((10, 10, 10), LINE), ((215, 45, 30), 2), ((250, 100, 90), 3),
       ((255, 235, 205), 7), ((255, 185, 25), 6), ((45, 100, 40), 4),
       ((100, 170, 45), 4), ((45, 110, 160), 5), ((170, 195, 185), 0),
       ((130, 165, 185), 0), ((45, 80, 115), 1), ((235, 195, 135), 0),
       ((195, 160, 130), 0), ((100, 55, 30), 2))
cache = {}

# tree decoration in character cells (column, row, color)
ORNAMENT_STARS = ((22, 8), (24, 11), (28, 12), (20, 15), (17, 16), (26, 5))
ORNAMENT_SMALL = ((25, 4, 2), (22, 6, 6), (28, 9, 2), (24, 13, 3), (30, 16, 2))
ORNAMENT_BIG = ((25, 7, 5), (20, 11, 2), (26, 11, 6), (18, 14, 5), (23, 16, 6),
                (27, 16, 2))

def classify(r, g, b):
    key = (r >> 3, g >> 3, b >> 3)
    if key not in cache:
        cache[key] = min(REF, key=lambda q: (q[0][0] - r) ** 2 +
                         (q[0][1] - g) ** 2 + (q[0][2] - b) ** 2)[1]
    return cache[key]

src = [classify(*raw[i:i + 3]) for i in range(0, len(raw), 3)]
scr = bytearray(6912)

# --- Socks: move them so that each leg fills exactly two cell columns
# --- (letter, center x, center y in the picture), target: cell (c, r)
SOCKS = (('A', 18.8, 28.5), ('D', 44.7, 29.5), ('V', 70.5, 30.2),
         ('E', 93.4, 30.9), ('N', 115.3, 31.9), ('T', 138.5, 32.6),
         ('O', 19.6, 76.5), ('F', 44.8, 76.7), ('C', 69.2, 76.7),
         ('O', 93.0, 76.7), ('D', 115.3, 76.7), ('E', 137.1, 76.5))
moved = []
for k, (ch, mx, my) in enumerate(SOCKS):
    mx, my = round(mx * K), round(my * K)
    c, r = 1 + 3 * (k % 6), 3 if k < 6 else 9
    # connected area of red, white and outline
    todo, part = [(mx + dx, my) for dx in range(-6 * K, 6 * K)], {}
    while todo:
        x, y = todo.pop()
        if ((x, y) in part or not 0 <= x < W or not 0 <= y < H or
                abs(x - mx) > 17 * K or abs(y - my) > 28 * K):
            continue
        v = src[y * W + x]
        if v not in (2, 7, LINE):
            continue
        part[x, y] = v
        todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    moved.append((ch, c, r, mx, my, part))
for _, _, _, _, _, part in moved:
    for x, y in part:
        src[y * W + x] = 0
for ch, c, r, mx, my, part in moved:
    dx, dy = (8 * c + 7) * K - mx, (8 * r + 8) * K - my
    # The red begins straight at the cell border above the letter ...
    edge = 8 * r * K
    new, top = {}, {}
    for (x, y), v in part.items():
        letter = abs(x - mx) < 7.5 * K and abs(y - my) < 7.5 * K
        x, y = x + dx, y + dy
        if y >= edge and (v == 2 or letter):
            new[x, y] = 2
            top[x] = min(y, top.get(x, y))
    for x, y0 in top.items():
        if y0 < edge + 6 * K:
            new.update({(x, y): 2 for y in range(edge, y0)})
    # ... and the cuff is drawn again at an angle. The leg fills exactly the
    # cells c and c + 1, there is only white and red there. To the left and
    # right of it the cuff sticks out, there is only white and black there
    left, upper = 8 * c - 4, 8 * (r - 1)
    paint = {}
    for x in range(left, left + 22):
        u = x - left
        low = upper + round(8 * u / 21)
        high = low - 10
        for y in range(high, low):
            if not (u in (0, 21) and y in (high, low - 1)):
                paint[x, y] = 7
        if 8 * c <= x < 8 * c + 16:
            for y in range(low, upper + 8):
                paint[x, y] = 2
    for i in range(4):                                       # loop
        for y in range(upper - 14, upper - 9):
            if y in (upper - 14, upper - 10) or i in (0, 3):
                paint[left + i, y] = 7
    for (x, y), v in paint.items():
        new.update({(x * K + i, y * K + j): v for i in range(K) for j in range(K)})
    # smooth the leg: straight on the right, slowly widening on the left
    for y in range(edge, edge + 18 * K):
        for x in range(8 * c * K, (8 * c + 16) * K):
            new[x, y] = 2
    for x, y in list(new):
        px, py = x // K, y // K
        if (py >= 8 * r and px < 8 * c - (py - 8 * r) // 3 or
                px >= 8 * c + 16 and (8 * r <= py < 8 * r + 16 or
                                      py >= 8 * r + 23 - (px - 8 * c - 16))):
            del new[x, y]
    # wall joints in the cells of the sock would become red or white
    for cx, cy in {(x // (8 * K), y // (8 * K)) for x, y in new}:
        for y in range(8 * K * cy, 8 * K * (cy + 1)):
            for x in range(8 * K * cx, 8 * K * (cx + 1)):
                if src[y * W + x] == 1:
                    src[y * W + x] = 0
    for (x, y), v in new.items():
        if 0 <= x < W and 0 <= y < H:
            src[y * W + x] = v

def put(c, r, rows, attr):
    for y in range(8):
        yy = 8 * r + y
        scr[(yy & 0xC0) << 5 | (yy & 7) << 8 | (yy & 0x38) << 2 | c] = rows[y]
    scr[6144 + 32 * r + c] = attr

for r in range(24):
    for c in range(32):
        cell = []
        for y in range(8):
            for x in range(8):
                n = [0] * 9
                for j in range(K):
                    o = ((8 * r + y) * K + j) * W + (8 * c + x) * K
                    for v in src[o:o + K]:
                        n[v] += 1
                cell.append(n)
        for n in cell:
            n[0] += n[LINE]
        paper, ink = max(combinations(range(8), 2), key=lambda p: sum(
            max(n[p[0]], n[p[1]]) ** 2 for n in cell))
        rows = [sum((cell[8 * y + x][ink] >= cell[8 * y + x][paper])
                    << (7 - x) for x in range(8)) for y in range(8)]
        put(c, r, rows, (0 if (paper, ink) == (0, 1) else 64) | paper << 3 | ink)

# --- Letters on the socks, 7 x 7 dots, height doubled
LETTERS = {
    'A': '0011100 0110110 1100011 1100011 1111111 1100011 1100011',
    'D': '1111100 1100110 1100011 1100011 1100011 1100110 1111100',
    'V': '1100011 1100011 1100011 1100011 0110110 0011100 0001000',
    'E': '1111111 1100000 1100000 1111110 1100000 1100000 1111111',
    'N': '1100011 1110011 1111011 1111111 1101111 1100111 1100011',
    'T': '1111111 0011100 0011100 0011100 0011100 0011100 0011100',
    'O': '0111110 1100011 1100011 1100011 1100011 1100011 0111110',
    'F': '1111111 1100000 1100000 1111110 1100000 1100000 1100000',
    'C': '0111111 1100000 1100000 1100000 1100000 1100000 0111111'}
for ch, c, r, _, _, _ in moved:
    rows = [0] + [int(b, 2) << 5 for b in LETTERS[ch].split() for _ in (0, 1)] + [0]
    for i in (0, 1):
        for j in (0, 1):
            put(c + i, r + j, [v >> (8 - 8 * i) & 255 for v in rows[8 * j:8 * j + 8]],
                64 | 2 << 3 | 7)

# --- Tree decoration: paint the converted one green, then draw it again
def color(x, y):
    a = scr[6144 + 32 * (y >> 3) + (x >> 3)]
    b = scr[(y & 0xC0) << 5 | (y & 7) << 8 | (y & 0x38) << 2 | x >> 3]
    return a & 7 if b >> (7 - (x & 7)) & 1 else a >> 3 & 7

canvas = [[color(x, y) for x in range(256)] for y in range(192)]
# remove stray red and white pixels between the socks
seen = set()
for y0 in range(104):
    for x0 in range(152):
        if canvas[y0][x0] in (2, 7) and (x0, y0) not in seen:
            todo, part = [(x0, y0)], set()
            while todo:
                x, y = todo.pop()
                if ((x, y) in part or not 0 <= x < 152 or not 0 <= y < 104 or
                        canvas[y][x] not in (2, 7)):
                    continue
                part.add((x, y))
                todo += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
            seen |= part
            if len(part) < 14:
                for x, y in part:
                    if scr[6144 + 32 * (y >> 3) + (x >> 3)] >> 3 & 7 == 0:
                        scr[(y & 0xC0) << 5 | (y & 7) << 8 | (y & 0x38) << 2 |
                            x >> 3] &= ~(128 >> (x & 7))

span = {}                                # left and right edge of the tree
for y in range(17, 146):
    xs = [x for x in range(120, 256) if canvas[y][x] == 4]
    span[y] = (min(xs), max(xs))
touched = {(27, 5)}

def green(x0, y0, radius):
    for y in range(max(17, round(y0 - radius)), min(146, round(y0 + radius) + 1)):
        for x in range(round(x0 - radius), min(256, round(x0 + radius) + 1)):
            if ((x - x0) ** 2 + (y - y0) ** 2 <= radius ** 2 and
                    span[y][0] <= x <= span[y][1]):
                canvas[y][x] = 4
                touched.add((x >> 3, y >> 3))

for x, y, radius in ((205, 38, 8), (184, 56, 9), (204, 64, 11), (227, 81, 9),
                     (167, 93, 9), (212, 93, 9), (183, 103, 11), (214, 112, 9),
                     (153, 119, 10), (190, 134, 9), (223, 138, 10), (244, 130, 8),
                     (181, 70, 8), (218, 48, 7), (198, 94, 8), (230, 103, 8),
                     (169, 128, 9), (144, 131, 8), (193, 40, 5), (195, 116, 5),
                     (151, 140, 5)):
    green(x, y, radius)

CHAINS = (((186, 45), (193, 49), (202, 53), (212, 56), (221, 56)),
          ((169, 80), (178, 83), (187, 84), (197, 82), (207, 78), (216, 72), (223, 65)),
          ((155, 104), (165, 111), (177, 117), (190, 121), (205, 124), (218, 122),
           (228, 119), (241, 111)))
beads = []
for chain in CHAINS:
    walk = []
    for (x0, y0), (x1, y1) in zip(chain, chain[1:]):
        n = 4 * max(abs(x1 - x0), abs(y1 - y0))
        walk += [(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n) for i in range(n)]
    for x, y in walk:
        green(x, y, 4)
    last = None
    for x, y in walk:
        if last is None or (x - last[0]) ** 2 + (y - last[1]) ** 2 >= 16:
            last = (x, y)
            beads.append((round(x), round(y)))

for c, r in touched:                     # cells touched: green on black
    put(c, r, [sum((canvas[8 * r + y][8 * c + x] != 0) << (7 - x) for x in range(8))
               for y in range(8)], 64 | 4)

# beads red on green; only in cells that are completely inside the tree
cells = {}
for x, y in beads:
    for px, py in ((x, y - 1), (x - 1, y), (x, y), (x + 1, y), (x, y + 1),
                   (x + 1, y + 1), (x - 1, y + 1), (x + 1, y - 1), (x - 1, y - 1)):
        cells.setdefault((px >> 3, py >> 3), set()).add((px & 7, py & 7))
for (c, r), dots in cells.items():
    if all(span[y][0] <= 8 * c and 8 * c + 7 <= span[y][1]
           for y in range(8 * r, 8 * r + 8)):
        put(c, r, [sum(((x, y) in dots) << (7 - x) for x in range(8))
                   for y in range(8)], 64 | 4 << 3 | 2)

STAR = (0x18, 0x18, 0xFF, 0x7E, 0x3C, 0x7E, 0x66, 0xC3)
SMALL = (0x3C, 0x7E, 0xFF, 0xFF, 0xFF, 0xFF, 0x7E, 0x3C)
BIG = (0x03C0, 0x0FF0, 0x1FF8, 0x3FFC, 0x7FFE, 0x7FFE, 0xFFFF, 0xFFFF,
       0xFFFF, 0xFFFF, 0x7FFE, 0x7FFE, 0x3FFC, 0x1FF8, 0x0FF0, 0x03C0)
for c, r in ORNAMENT_STARS:
    put(c, r, STAR, 64 | 4 << 3 | 6)
for c, r, col in ORNAMENT_SMALL:
    put(c, r, SMALL, 64 | 4 << 3 | col)
for c, r, col in ORNAMENT_BIG:
    for i in (0, 1):
        for j in (0, 1):
            put(c + i, r + j, [BIG[8 * j + y] >> (8 - 8 * i) & 255
                               for y in range(8)], 64 | 4 << 3 | col)

# lettering on the empty wall
dots = set().union(*SPECTRUM)
for c, r in [(c, r) for r in (13, 14) for c in range(16)]:
    put(c, r, [sum(((8 * c + x, 8 * r + y) in dots) << (7 - x) for x in range(8))
               for y in range(8)], 64 | 7)

# While loading, everything is black on white. To avoid bright squares in the
# tree and socks then, green or (only in the letter cells) red becomes the
# ink there
letters = {(c + i, r + j) for _, c, r, _, _, _ in moved
           for i in (0, 1) for j in (0, 1)}
for r in range(24):
    for c in range(32):
        a = scr[6144 + 32 * r + c]
        paper, ink = a >> 3 & 7, a & 7
        if paper == 4 or (c, r) in letters:
            rows = [scr[(8 * r + y & 0xC0) << 5 | y << 8 | (8 * r & 0x38) << 2 | c] ^ 255
                    for y in range(8)]
            put(c, r, rows, a & 64 | ink << 3 | paper)

open(sys.argv[2], 'wb').write(scr)
