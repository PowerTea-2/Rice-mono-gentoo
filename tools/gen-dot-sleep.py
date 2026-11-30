#!/usr/bin/env python3
"""Render Dot (asleep) for the lock screen: dotfiles/hypr/dot-sleep.png.

Same 11x9 frame as components/Mascot.qml with eyes shut, in muted greys,
plus a dot-matrix Z. Needs Pillow. Transparent background.
"""
from pathlib import Path
from PIL import Image, ImageDraw

BODY = [".....A.....", ".....#.....", "..#######..", ".#.......#.",
        ".#.......#.", ".#.##.##.#.", ".#...#...#.", "..#######..", "..#.....#.."]
Z = [(12, 4), (13, 4), (14, 4), (15, 4), (14, 5), (13, 6), (12, 7), (13, 7), (14, 7), (15, 7)]
DOT, GAP = 6, 3
PITCH = DOT + GAP
OUT = Path(__file__).resolve().parent.parent / "dotfiles" / "hypr" / "dot-sleep.png"

img = Image.new("RGBA", (18 * PITCH, 9 * PITCH), (0, 0, 0, 0))
draw = ImageDraw.Draw(img)


def put(col, row, rgb):
    x, y = col * PITCH, row * PITCH
    draw.rectangle([x, y, x + DOT - 1, y + DOT - 1], fill=rgb + (255,))


for r, line in enumerate(BODY):
    for c, ch in enumerate(line):
        if ch == "#":
            put(c, r, (160, 160, 160))
        elif ch == "A":
            put(c, r, (112, 112, 112))
for c, r in Z:
    put(c, r, (96, 96, 96))

img.save(OUT)
print(OUT, img.size)
