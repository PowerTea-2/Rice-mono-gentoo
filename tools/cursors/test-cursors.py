#!/usr/bin/env python3
"""Checks the committed MONO SLATE cursor theme (dotfiles/icons/MonoSlate):
every file is a well-formed XCursor with all sizes, hotspots inside the
image and on the shape, premultiplied pixels, the busy cursors animated;
the names toolkits ask for exist; links resolve; and, with PySide6, the
files are exactly what gen-cursors.py draws now.

usage: tools/cursors/test-cursors.py
"""
import importlib.util, os, struct, sys, tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
THEME = HERE.parents[1] / "dotfiles" / "icons" / "MonoSlate"
CURSORS = THEME / "cursors"
SIZES = (24, 32, 36, 48, 64, 72, 96)
IMAGE = 0xFFFD0002

# Names asked for by CSS (and so GTK, Qt, Chromium, Firefox, and Hyprland's
# cursor-shape protocol), plus the X11 names older apps use.
REQUIRED = """default pointer context-menu help progress wait cell crosshair text vertical-text
alias copy move no-drop not-allowed grab grabbing all-scroll col-resize row-resize
n-resize e-resize s-resize w-resize ne-resize nw-resize se-resize sw-resize
ew-resize ns-resize nesw-resize nwse-resize zoom-in zoom-out
left_ptr hand2 xterm watch left_ptr_watch fleur crossed_circle question_arrow
sb_h_double_arrow sb_v_double_arrow top_left_corner bottom_right_corner top_side left_side
openhand closedhand dnd-copy dnd-move dnd-link dnd-none""".split()
ANIMATED = {"wait": 8, "progress": 8}
RINGS = {"wait", "grab", "grabbing"}

failures = 0


def check(cond, what):
    global failures
    if cond:
        print(f"ok      {what}")
    else:
        failures += 1
        print(f"FAIL    {what}")


def parse(data):
    """[(nominal, width, height, xhot, yhot, delay, pixels)] or raises."""
    magic, hsize, version, ntoc = struct.unpack_from("<4sIII", data, 0)
    assert magic == b"Xcur" and hsize == 16 and version == 0x10000, "bad header"
    images = []
    for i in range(ntoc):
        kind, nominal, pos = struct.unpack_from("<3I", data, 16 + 12 * i)
        assert kind == IMAGE, "not an image entry"
        csize, ckind, cnominal, cversion, w, h, xhot, yhot, delay = struct.unpack_from("<9I", data, pos)
        assert (csize, ckind, cnominal, cversion) == (36, IMAGE, nominal, 1), "chunk header doesn't match its entry"
        start = pos + 36
        pixels = data[start:start + w * h * 4]
        assert len(pixels) == w * h * 4, "pixels cut short"
        images.append((nominal, w, h, xhot, yhot, delay, pixels))
    return images


files = sorted(p for p in CURSORS.iterdir() if not p.is_symlink())
links = sorted(p for p in CURSORS.iterdir() if p.is_symlink())
check(len(files) >= 20, f"{len(files)} drawn cursors, {len(links)} linked names")
check((THEME / "index.theme").read_text().splitlines()[:4] ==
      ["[Icon Theme]", "Name=MonoSlate", (THEME / "index.theme").read_text().splitlines()[2], "Inherits=Adwaita"],
      "index.theme names the theme and falls back to Adwaita")

bad = []
for f in files:
    try:
        images = parse(f.read_bytes())
        frames = ANIMATED.get(f.name, 1)
        by_size = {}
        for nominal, w, h, xhot, yhot, delay, pixels in images:
            by_size.setdefault(nominal, []).append((w, h, xhot, yhot, delay, pixels))
        assert tuple(sorted(by_size)) == SIZES, f"sizes {sorted(by_size)}"
        for nominal, imgs in by_size.items():
            assert len(imgs) == frames, f"{len(imgs)} frames at {nominal}"
            for w, h, xhot, yhot, delay, pixels in imgs:
                assert (w, h) == (nominal, nominal), "image not nominal size"
                assert 0 <= xhot < w and 0 <= yhot < h, "hotspot outside"
                assert (delay > 0) == (frames > 1), "delay"
                px = struct.unpack(f"<{w * h}I", pixels)
                assert any(p >> 24 for p in px), "empty image"
                for p in px:
                    a, r, g, b = p >> 24, (p >> 16) & 255, (p >> 8) & 255, p & 255
                    if r > a or g > a or b > a:
                        raise AssertionError("not premultiplied")
                if f.name in RINGS:
                    # Dots around an empty middle: the hotspot is the middle.
                    assert abs(xhot - w / 2) <= 1 and abs(yhot - h / 2) <= 1, f"hotspot off centre at {nominal}"
                else:
                    # The hotspot sits on (or right next to) the drawn shape.
                    near = [px[y * w + x] >> 24 for y in range(max(0, yhot - 1), min(h, yhot + 2))
                            for x in range(max(0, xhot - 1), min(w, xhot + 2))]
                    assert max(near) > 0, f"hotspot off the shape at {nominal}"
    except (AssertionError, struct.error) as e:
        bad.append(f"{f.name}: {e}")
check(not bad, "every cursor: XCursor format, all sizes, frames, hotspots, premultiplied pixels"
      + ("" if not bad else ": " + "; ".join(bad[:5])))

dangling = [l.name for l in links if not (l.resolve().is_file() and l.resolve().parent == CURSORS.resolve())]
check(not dangling, "every linked name points at a cursor in the theme" + ("" if not dangling else ": " + ", ".join(dangling)))
missing = [n for n in REQUIRED if not (CURSORS / n).exists()]
check(not missing, "the names toolkits ask for exist" + ("" if not missing else ": " + ", ".join(missing)))

# The diagonals the way Adwaita and Qt name them.
check(os.readlink(CURSORS / "bd_double_arrow") == "nwse-resize" and os.readlink(CURSORS / "size_bdiag") == "nesw-resize",
      "bd_double_arrow is \\, size_bdiag is /")

# libXcursor (what X11 apps, GTK 3 and Qt load cursors with) reads them, by
# theme name through XCURSOR_PATH, picking the nearest size.
try:
    import ctypes
    lib = ctypes.CDLL("libXcursor.so.1")
except OSError:
    lib = None
if lib is not None:
    class XcursorImage(ctypes.Structure):
        _fields_ = [("version", ctypes.c_uint), ("size", ctypes.c_uint), ("width", ctypes.c_uint),
                    ("height", ctypes.c_uint), ("xhot", ctypes.c_uint), ("yhot", ctypes.c_uint),
                    ("delay", ctypes.c_uint), ("pixels", ctypes.c_void_p)]

    class XcursorImages(ctypes.Structure):
        _fields_ = [("nimage", ctypes.c_int), ("images", ctypes.POINTER(ctypes.POINTER(XcursorImage))),
                    ("name", ctypes.c_char_p)]

    lib.XcursorLibraryLoadImages.restype = ctypes.POINTER(XcursorImages)
    lib.XcursorLibraryLoadImages.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_int]
    lib.XcursorImagesDestroy.argtypes = [ctypes.POINTER(XcursorImages)]
    os.environ["XCURSOR_PATH"] = str(THEME.parent)
    got = []
    for name, size in (("left_ptr", 24), ("hand2", 36), ("watch", 30), ("xterm", 48)):
        r = lib.XcursorLibraryLoadImages(name.encode(), b"MonoSlate", size)
        if not r:
            got.append(f"{name}: none")
            continue
        first = r.contents.images[0].contents
        got.append(f"{name}: {r.contents.nimage}x{first.width}")
        lib.XcursorImagesDestroy(r)
    check(got == ["left_ptr: 1x24", "hand2: 1x36", "watch: 8x32", "xterm: 1x48"],
          "libXcursor loads the theme by name at the nearest size: " + ", ".join(got))
else:
    print("skip    libXcursor load (not installed)")

# The committed files are what the generator draws now.
try:
    import PySide6  # noqa: F401
    have_qt = True
except ImportError:
    have_qt = False
if have_qt:
    spec = importlib.util.spec_from_file_location("gen_cursors", HERE / "gen-cursors.py")
    gen = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(gen)
    from PySide6.QtGui import QGuiApplication
    app = QGuiApplication.instance() or QGuiApplication([])
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp) / "MonoSlate"
        gen.write_theme(out)
        differ = []
        for p in sorted((out / "cursors").iterdir()):
            mine = CURSORS / p.name
            if p.is_symlink():
                if not mine.is_symlink() or os.readlink(mine) != os.readlink(p):
                    differ.append(p.name)
            elif mine.is_symlink() or not mine.exists() or mine.read_bytes() != p.read_bytes():
                differ.append(p.name)
        extra = sorted({p.name for p in CURSORS.iterdir()} - {p.name for p in (out / "cursors").iterdir()})
        same_index = (out / "index.theme").read_text() == (THEME / "index.theme").read_text()
        check(not differ and not extra and same_index,
              "committed theme matches gen-cursors.py (run it after changing a cursor)"
              + ("" if not (differ or extra) else ": " + ", ".join(differ + extra)))
else:
    print("skip    regenerating (no PySide6)")

print(f"test-cursors: {'ok' if not failures else f'{failures} failure(s)'}")
sys.exit(1 if failures else 0)
