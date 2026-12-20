#!/usr/bin/env python3
"""MONO SLATE OLED wallpapers: dot-matrix pictures on true black.

    tools/wallpapers/gen-wallpapers.py [OUT_DIR] [--check]

OUT_DIR defaults to dotfiles/wallpapers (listed in the picker, Super + B).
--check draws them again and compares the pixels with the files there.

Made for an OLED panel: true black around everything (those pixels are
off), dots no brighter than a mid grey, and red (#D71921) only as one small
mark. 3840 x 2400 (16:10); the shell crops to fill other shapes.

Needs PySide6.
"""
import math, os, sys
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
from PySide6.QtCore import QPointF, Qt
from PySide6.QtGui import QColor, QGuiApplication, QImage, QPainter

LAPTOP = Path(__file__).resolve().parents[2]
W, H = 3840, 2400
RED = QColor(0xD7, 0x19, 0x21)


def grey(v):
    return QColor(v, v, v)


def canvas():
    img = QImage(W, H, QImage.Format_RGB32)
    img.fill(QColor(0, 0, 0))
    p = QPainter(img)
    p.setRenderHint(QPainter.Antialiasing)
    p.setPen(Qt.NoPen)
    return img, p


def dot(p, x, y, r, color):
    p.setBrush(color)
    p.drawEllipse(QPointF(x, y), r, r)


def dot_grid():
    """An even grid of dim dots, one red."""
    img, p = canvas()
    step = 48
    cols, rows = W // step, H // step
    ox, oy = (W - (cols - 1) * step) / 2, (H - (rows - 1) * step) / 2
    for j in range(rows):
        for i in range(cols):
            dot(p, ox + i * step, oy + j * step, 3, grey(0x30))
    dot(p, ox + round(cols * 0.72) * step, oy + round(rows * 0.64) * step, 8, RED)
    p.end()
    return img


def dot_horizon():
    """Black above, dots growing towards the bottom edge: a halftone dusk."""
    img, p = canvas()
    step = 40
    cols, rows = W // step + 1, H // step + 1
    for j in range(rows):
        y = j * step + step / 2
        t = (y / H - 0.45) / 0.55          # 0 at 45 % down, 1 at the bottom
        if t <= 0:
            continue
        r = 1.2 + 9.0 * t ** 1.6
        v = round(0x18 + (0x46 - 0x18) * t)
        shift = step / 2 if j % 2 else 0
        for i in range(cols):
            dot(p, i * step + shift, y, r, grey(v))
    dot(p, W * 0.5, H * 0.45 - 60, 9, RED)
    p.end()
    return img


def dot_ring():
    """A large ring of dots, off centre, like a glyph light; one dot red."""
    img, p = canvas()
    cx, cy, rad = W * 0.62, H * 0.5, H * 0.33
    n = 120
    for k in range(n):
        a = 2 * math.pi * k / n - math.pi / 2
        dot(p, cx + rad * math.cos(a), cy + rad * math.sin(a), 7, grey(0x46))
    for k in range(n // 2):                # a fainter inner ring
        a = 2 * math.pi * k / (n // 2) - math.pi / 2
        dot(p, cx + rad * 0.82 * math.cos(a), cy + rad * 0.82 * math.sin(a), 3, grey(0x22))
    a = 2 * math.pi * 17 / n - math.pi / 2
    dot(p, cx + rad * math.cos(a), cy + rad * math.sin(a), 9, RED)
    p.end()
    return img


def dot_wave():
    """A field of dots sized by two crossing waves: slate, in the dark."""
    img, p = canvas()
    step = 36
    cols, rows = W // step + 1, H // step + 1
    for j in range(rows):
        for i in range(cols):
            x, y = i * step + step / 2, j * step + step / 2
            w = (math.sin(x / 420 + y / 900) + math.sin(y / 330 - x / 1300)) / 2   # -1 … 1
            t = max(0.0, w)
            if t < 0.05:
                continue
            dot(p, x, y, 0.8 + 6.5 * t, grey(round(0x14 + (0x3a - 0x14) * t)))
    p.end()
    return img


WALLPAPERS = {
    "dot-grid": dot_grid,
    "dot-horizon": dot_horizon,
    "dot-ring": dot_ring,
    "dot-wave": dot_wave,
}


def main(argv):
    check = "--check" in argv
    args = [a for a in argv if not a.startswith("--")]
    out = Path(args[0]) if args else LAPTOP / "dotfiles" / "wallpapers"
    app = QGuiApplication.instance() or QGuiApplication(sys.argv[:1])
    bad = 0
    if not check:
        out.mkdir(parents=True, exist_ok=True)
    for name, draw in WALLPAPERS.items():
        img = draw()
        path = out / f"{name}.png"
        if check:
            have = QImage(str(path))
            same = not have.isNull() and have.convertToFormat(QImage.Format_RGB32) == img
            print(f"{'ok' if same else 'FAIL'}      {path.name} matches gen-wallpapers.py")
            bad += not same
        elif not img.save(str(path), "PNG", 0):
            print(f"error: couldn't write {path}", file=sys.stderr)
            bad += 1
    del app
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
