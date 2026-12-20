#!/usr/bin/env python3
"""MONO SLATE cursor theme: draws every cursor and writes an XCursor theme.

    tools/cursors/gen-cursors.py [OUT_DIR] [--sheet PNG]

OUT_DIR defaults to dotfiles/icons/MonoSlate (the theme both the desktop and
the laptop install). --sheet also renders every cursor on a dark and a light
strip, for looking at.

Look: a near-white shape with a black outline (it reads on black OLED
panels and on white pages), red (#D71921) as the only colour, and the dot
motif of the shell (busy rings, the grab grip). Drawn on a 32-unit grid and
rendered at each size, so every size is sharp.

Needs PySide6 (for drawing). The output is committed: installing the theme
needs nothing but a link. Anything not drawn here falls back to Adwaita
(index.theme: Inherits).
"""
import math, os, struct, sys
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import (QColor, QGuiApplication, QImage, QPainter, QPainterPath,
                           QPainterPathStroker, QPen, QPolygonF, QTransform)

REPO = Path(__file__).resolve().parents[2]
NAME = "MonoSlate"
SIZES = (24, 32, 36, 48, 64, 72, 96)   # 1x, 1.25x, 1.5x, 2x, 2.5x, 3x, 4x of 24 (32 doubles as 1.33x)
GRID = 32.0

WHITE = QColor("#f4f4f4")
BLACK = QColor("#000000")
RED = QColor("#d71921")
OUT = 1.5   # outline, outside the shape, in grid units

# ── Drawing helpers (grid units) ─────────────────────────────────────────────


def poly(*pts):
    path = QPainterPath()
    path.addPolygon(QPolygonF([QPointF(x, y) for x, y in pts]))
    path.closeSubpath()
    return path


def circle(cx, cy, r):
    path = QPainterPath()
    path.addEllipse(QPointF(cx, cy), r, r)
    return path


def stroke(width, *pts, cap=Qt.FlatCap):
    """A filled shape following the line through pts."""
    line = QPainterPath(QPointF(*pts[0]))
    for p in pts[1:]:
        line.lineTo(QPointF(*p))
    s = QPainterPathStroker()
    s.setWidth(width)
    s.setCapStyle(cap)
    s.setJoinStyle(Qt.MiterJoin)
    return s.createStroke(line).simplified()


def union(*paths):
    out = QPainterPath()
    out.setFillRule(Qt.WindingFill)
    for p in paths:
        out = out.united(p)
    return out.simplified()


def moved(path, dx, dy):
    return QTransform().translate(dx, dy).map(path)


def turned(path, degrees, cx=16, cy=16):
    return QTransform().translate(cx, cy).rotate(degrees).translate(-cx, -cy).map(path)


def outlined(p, path, fill=WHITE, out=OUT, alpha=1.0):
    """The shape in `fill` with a black outline `out` wide around it."""
    p.setOpacity(alpha)
    p.setPen(QPen(BLACK, 2 * out, Qt.SolidLine, Qt.RoundCap, Qt.RoundJoin))
    p.setBrush(Qt.NoBrush)
    p.drawPath(path)
    p.setPen(Qt.NoPen)
    p.setBrush(fill)
    p.drawPath(path)
    p.setOpacity(1.0)


def plain(p, path, fill):
    p.setPen(Qt.NoPen)
    p.setBrush(fill)
    p.drawPath(path)


# ── Shapes ───────────────────────────────────────────────────────────────────

# The arrow: tip at (5, 3), a short tail.
ARROW = poly((5, 3), (5, 24.6), (10.1, 19.9), (13.4, 27.6), (17.0, 26.0), (13.8, 18.6), (20.4, 18.6))
ARROW_HOT = (5, 3)
MIRRORED = QTransform().translate(32, 0).scale(-1, 1).map(ARROW)


def arrow(p, shape=ARROW):
    outlined(p, shape)


def badge(p, glyph=None, fill=RED, cx=24.5, cy=24.5, r=5.6):
    """A round red tag at the arrow's lower right, with a white glyph."""
    outlined(p, circle(cx, cy, r), fill=fill, out=1.2)
    if glyph is not None:
        plain(p, moved(glyph, cx, cy), WHITE)


def dot_ring(p, frame, cx, cy, radius, dot, out, n=8):
    """n dots on a ring, the head (red) moving one place a frame, a fading trail."""
    trail = (1.0, 0.78, 0.6, 0.46, 0.36, 0.29, 0.24, 0.2)
    for i in range(n):
        a = 2 * math.pi * i / n - math.pi / 2
        x, y = cx + radius * math.cos(a), cy + radius * math.sin(a)
        age = (frame - i) % n
        outlined(p, circle(x, y, dot), fill=RED if age == 0 else WHITE, out=out, alpha=trail[min(age, 7)])


def double_arrow(length=22.0, head=6.4, width=2.4, bar=False):
    """Horizontal, centred on (16, 16)."""
    half = length / 2
    shaft = stroke(width, (16 - half + head * 0.8, 16), (16 + half - head * 0.8, 16))
    left = poly((16 - half, 16), (16 - half + head, 16 - head * 0.85), (16 - half + head, 16 + head * 0.85))
    right = poly((16 + half, 16), (16 + half - head, 16 - head * 0.85), (16 + half - head, 16 + head * 0.85))
    parts = [shaft, left, right]
    if bar:
        parts = [stroke(width, (16 - half + head * 0.8, 16), (13.6, 16)),
                 stroke(width, (18.4, 16), (16 + half - head * 0.8, 16)), left, right,
                 stroke(2.2, (14.6, 7), (14.6, 25)), stroke(2.2, (17.4, 7), (17.4, 25))]
    return union(*parts)


def plus_glyph(size=6.4, width=1.9):
    h = size / 2
    return union(stroke(width, (-h, 0), (h, 0)), stroke(width, (0, -h), (0, h)))


def minus_glyph(size=6.4, width=1.9):
    return stroke(width, (-size / 2, 0), (size / 2, 0))


def question_glyph():
    hook = QPainterPath()
    hook.moveTo(-2.2, -1.6)
    hook.arcTo(QRectF(-2.2, -4.0, 4.4, 4.2), 180, -250)
    hook.lineTo(0.0, 1.0)
    s = QPainterPathStroker()
    s.setWidth(1.7)
    s.setCapStyle(Qt.RoundCap)
    s.setJoinStyle(Qt.RoundJoin)
    return union(s.createStroke(hook), circle(0, 3.2, 1.0))


def ibeam():
    return union(stroke(2.2, (16, 6.5), (16, 25.5)),
                 stroke(2.0, (11.8, 6.5), (20.2, 6.5), cap=Qt.RoundCap),
                 stroke(2.0, (11.8, 25.5), (20.2, 25.5), cap=Qt.RoundCap))


def crosshair():
    return union(stroke(2.0, (16, 4.5), (16, 12.5)), stroke(2.0, (16, 19.5), (16, 27.5)),
                 stroke(2.0, (4.5, 16), (12.5, 16)), stroke(2.0, (19.5, 16), (27.5, 16)))


def four_way():
    head, tip, base = 4.6, 12.5, 8.2
    parts = [stroke(2.2, (16, 16 - base + 0.5), (16, 16 + base - 0.5)),
             stroke(2.2, (16 - base + 0.5, 16), (16 + base - 0.5, 16))]
    for deg in (0, 90, 180, 270):
        parts.append(turned(poly((16, 16 - tip), (16 - head, 16 - base), (16 + head, 16 - base)), deg))
    return union(*parts)


def menu_glyph():
    return union(*(stroke(1.5, (-2.6, y), (2.6, y)) for y in (-2.2, 0, 2.2)))


def link_glyph():
    return union(stroke(1.7, (-2.2, 2.2), (2.0, -2.0)), poly((2.9, -2.9), (-0.9, -2.9), (2.9, 0.9)))


def not_allowed(r=9.0, width=3.0):
    ring = QPainterPath()
    ring.setFillRule(Qt.OddEvenFill)
    ring.addEllipse(QPointF(16, 16), r, r)
    ring.addEllipse(QPointF(16, 16), r - width, r - width)
    k = (r - width / 2) / math.sqrt(2)
    return union(ring, stroke(width, (16 - k, 16 - k), (16 + k, 16 + k)))


def lens(sign):
    ring = QPainterPath()
    ring.setFillRule(Qt.OddEvenFill)
    ring.addEllipse(QPointF(13.5, 13.5), 8.0, 8.0)
    ring.addEllipse(QPointF(13.5, 13.5), 5.6, 5.6)
    handle = stroke(3.4, (19.4, 19.4), (26.5, 26.5), cap=Qt.RoundCap)
    glyph = moved(plus_glyph(5.6, 1.8) if sign > 0 else minus_glyph(5.6, 1.8), 13.5, 13.5)
    return union(ring, handle), glyph


def grip(spacing, r):
    h = spacing / 2
    return [circle(16 + dx, 16 + dy, r) for dx in (-h, h) for dy in (-h, h)]


# ── The cursors: name → (frames, hotspot, delay ms) ──────────────────────────
# A frame is a function drawing on a painter in grid units.


def static(fn, hot):
    return ([fn], hot, 0)


def simple(path, hot, fill=WHITE):
    return static(lambda p: outlined(p, path, fill=fill), hot)


def with_badge(glyph=None, fill=RED, **kw):
    def draw(p):
        arrow(p)
        badge(p, glyph, fill, **kw)
    return static(draw, ARROW_HOT)


def wait_frame(k):
    return lambda p: dot_ring(p, k, 16, 16, 9.2, 2.3, 1.1)


def progress_frame(k):
    def draw(p):
        arrow(p)
        dot_ring(p, k, 24.2, 24.2, 4.9, 1.35, 0.8)
    return draw


def zoom(sign):
    shape, glyph = lens(sign)

    def draw(p):
        outlined(p, shape)
        plain(p, glyph, WHITE)
        outlined(p, glyph, fill=WHITE, out=0.9)
    return static(draw, (13.5, 13.5))


def grip_cursor(spacing, r, fill):
    def draw(p):
        for c in grip(spacing, r):
            outlined(p, c, fill=fill, out=1.2)
    return static(draw, (16, 16))


CURSORS = {
    "default": static(arrow, ARROW_HOT),
    "right_ptr": static(lambda p: arrow(p, MIRRORED), (32 - ARROW_HOT[0], ARROW_HOT[1])),
    # Links and buttons: the arrow with a red dot, the only colour.
    "pointer": with_badge(None, RED, cx=22.6, cy=25.0, r=3.4),
    "context-menu": with_badge(menu_glyph()),
    "help": with_badge(question_glyph()),
    "copy": with_badge(plus_glyph(5.4, 1.8)),
    "alias": with_badge(link_glyph()),
    "no-drop": static(lambda p: (arrow(p), outlined(p, moved(turned(not_allowed(4.6, 1.7), 0), 8.4, 8.4), fill=RED, out=1.0)), ARROW_HOT),
    "progress": ([progress_frame(k) for k in range(8)], ARROW_HOT, 90),
    "wait": ([wait_frame(k) for k in range(8)], (16, 16), 90),
    "text": simple(ibeam(), (16, 16)),
    "vertical-text": simple(turned(ibeam(), 90), (16, 16)),
    "crosshair": static(lambda p: (outlined(p, crosshair()), outlined(p, circle(16, 16, 1.7), fill=RED, out=1.0)), (16, 16)),
    "cell": simple(union(stroke(4.0, (16, 6), (16, 26)), stroke(4.0, (6, 16), (26, 16))), (16, 16)),
    "not-allowed": simple(not_allowed(), (16, 16), fill=RED),
    "move": simple(four_way(), (16, 16)),
    "grab": grip_cursor(8.0, 2.9, WHITE),
    "grabbing": grip_cursor(6.0, 2.5, WHITE),
    "ew-resize": simple(double_arrow(), (16, 16)),
    "ns-resize": simple(turned(double_arrow(), 90), (16, 16)),
    "nwse-resize": simple(turned(double_arrow(24.0), 45), (16, 16)),
    "nesw-resize": simple(turned(double_arrow(24.0), -45), (16, 16)),
    "col-resize": simple(double_arrow(bar=True), (16, 16)),
    "row-resize": simple(turned(double_arrow(bar=True), 90), (16, 16)),
    "zoom-in": zoom(1),
    "zoom-out": zoom(-1),
}

# Other names apps ask for (CSS, X11 and toolkit names) → a drawn cursor,
# matching Adwaita's links where it has them.
ALIASES = {
    "default": ["left_ptr", "arrow", "top_left_arrow", "dnd-move", "dnd-none", "move_ptr"],
    "pointer": ["hand2", "pointing_hand"],
    "context-menu": [],
    "help": ["question_arrow", "whats_this", "left_ptr_help", "dnd-ask"],
    "copy": ["dnd-copy"],
    "alias": ["link", "dnd-link"],
    "no-drop": [],
    "progress": ["left_ptr_watch", "half-busy"],
    "wait": ["watch"],
    "text": ["xterm", "ibeam"],
    "vertical-text": [],
    "crosshair": ["cross", "tcross", "cross_reverse", "diamond_cross"],
    "cell": ["plus"],
    "not-allowed": ["crossed_circle", "forbidden", "circle", "dnd-no-drop"],
    "move": ["fleur", "size_all", "all-scroll", "all-resize"],
    "grab": ["openhand", "hand", "hand1"],
    "grabbing": ["closedhand", "fist", "dnd-none-grab"],
    "ew-resize": ["e-resize", "w-resize", "h_double_arrow", "sb_h_double_arrow", "size_hor",
                  "left_side", "right_side"],
    "ns-resize": ["n-resize", "s-resize", "v_double_arrow", "sb_v_double_arrow", "size_ver",
                  "top_side", "bottom_side"],
    # Diagonals as Adwaita and Qt name them: bd_double_arrow and size_fdiag are "\".
    "nwse-resize": ["nw-resize", "se-resize", "size_fdiag", "bd_double_arrow", "top_left_corner",
                    "bottom_right_corner"],
    "nesw-resize": ["ne-resize", "sw-resize", "size_bdiag", "fd_double_arrow", "top_right_corner",
                    "bottom_left_corner"],
    "col-resize": ["split_h", "sb_h_double_arrow_bar"],
    "row-resize": ["split_v"],
    "zoom-in": ["zoom_in"],
    "zoom-out": ["zoom_out"],
    "right_ptr": ["draft_large", "draft_small"],
}
# "dnd-none-grab" and "sb_h_double_arrow_bar" aren't standard; keep only names
# toolkits use.
ALIASES["grabbing"].remove("dnd-none-grab")
ALIASES["col-resize"].remove("sb_h_double_arrow_bar")

# ── Rendering and the XCursor format ─────────────────────────────────────────


def render(fn, size):
    img = QImage(size, size, QImage.Format_ARGB32_Premultiplied)
    img.fill(Qt.transparent)
    p = QPainter(img)
    p.setRenderHint(QPainter.Antialiasing)
    p.scale(size / GRID, size / GRID)
    fn(p)
    p.end()
    return img


def argb(img):
    """Premultiplied ARGB, one little-endian uint32 a pixel (XCursor's layout)."""
    assert img.format() == QImage.Format_ARGB32_Premultiplied and sys.byteorder == "little"
    w, h = img.width(), img.height()
    bits = bytes(img.constBits())
    stride = img.bytesPerLine()
    return b"".join(bits[y * stride:y * stride + w * 4] for y in range(h))


IMAGE_TYPE = 0xFFFD0002


def xcursor(images):
    """images: (nominal size, QImage, xhot, yhot, delay ms) in order."""
    header = struct.pack("<4sIII", b"Xcur", 16, 0x10000, len(images))
    pos = 16 + 12 * len(images)
    toc, chunks = [], []
    for nominal, img, xhot, yhot, delay in images:
        chunk = struct.pack("<9I", 36, IMAGE_TYPE, nominal, 1, img.width(), img.height(), xhot, yhot, delay) + argb(img)
        toc.append(struct.pack("<3I", IMAGE_TYPE, nominal, pos))
        chunks.append(chunk)
        pos += len(chunk)
    return header + b"".join(toc) + b"".join(chunks)


def build(name):
    frames, (hx, hy), delay = CURSORS[name]
    images = []
    for size in SIZES:
        s = size / GRID
        xhot, yhot = min(size - 1, round(hx * s)), min(size - 1, round(hy * s))
        for fn in frames:
            images.append((size, render(fn, size), xhot, yhot, delay))
    return xcursor(images)


INDEX = f"""[Icon Theme]
Name={NAME}
Comment=MONO SLATE cursors: white, black outline, red accents
Inherits=Adwaita
"""


def write_theme(out):
    cursors = out / "cursors"
    cursors.mkdir(parents=True, exist_ok=True)
    for f in cursors.iterdir():
        f.unlink()
    for name in CURSORS:
        (cursors / name).write_bytes(build(name))
    for name, aliases in ALIASES.items():
        for alias in aliases:
            if alias not in CURSORS:
                os.symlink(name, cursors / alias)
    (out / "index.theme").write_text(INDEX)


def sheet(path, size=48):
    """Every cursor (first frame) on a black and a white strip."""
    names = list(CURSORS)
    pad = size // 2
    w = len(names) * (size + pad) + pad
    img = QImage(w, 2 * (size + 2 * pad), QImage.Format_ARGB32_Premultiplied)
    p = QPainter(img)
    p.fillRect(0, 0, w, size + 2 * pad, QColor("#000000"))
    p.fillRect(0, size + 2 * pad, w, size + 2 * pad, QColor("#f2f2f2"))
    for row in range(2):
        for i, name in enumerate(names):
            frames, (hx, hy), _ = CURSORS[name]
            x, y = pad + i * (size + pad), row * (size + 2 * pad) + pad
            p.drawImage(x, y, render(frames[min(2, len(frames) - 1)], size))
    p.end()
    img.save(str(path))


def main(argv):
    app = QGuiApplication.instance() or QGuiApplication([])
    out, sheet_png = REPO / "dotfiles" / "icons" / NAME, None
    args = list(argv)
    if "--sheet" in args:
        i = args.index("--sheet")
        sheet_png = Path(args[i + 1])
        del args[i:i + 2]
    if args:
        out = Path(args[0])
    write_theme(out)
    if sheet_png:
        sheet(sheet_png)
    print(f"{out}: {len(CURSORS)} cursors, {sum(len(a) for a in ALIASES.values())} names linked, sizes {', '.join(map(str, SIZES))}")
    del app


if __name__ == "__main__":
    main(sys.argv[1:])
