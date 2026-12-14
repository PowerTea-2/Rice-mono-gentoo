"""Shared MONO SLATE design tokens for the Plasma generators.

Reads quickshell/mono-slate/core/Theme.qml (palette) and Config.qml (default
accent). Colours are (r, g, b) tuples.
"""
import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
THEME = REPO / "quickshell/mono-slate/core/Theme.qml"
CONFIG = REPO / "quickshell/mono-slate/core/Config.qml"


def hex_rgb(h: str) -> tuple:
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def rgb(c) -> str:
    return ",".join(str(v) for v in c)


def load_tokens() -> dict:
    t = {k: hex_rgb(v) for k, v in
         re.findall(r'readonly property color (\w+): "(#[0-9A-Fa-f]{6})"', THEME.read_text())}
    m = re.search(r'property string accent: "(#[0-9A-Fa-f]{6})"', CONFIG.read_text())
    if not m:
        sys.exit("tokens: default accent not found in Config.qml")
    t["accent"] = hex_rgb(m.group(1))
    need = ["background", "surface", "elevated", "subtle", "border", "borderStrong", "text",
            "textSecondary", "textMuted", "textDisabled", "accent", "success", "warning", "error"]
    missing = [k for k in need if k not in t]
    if missing:
        sys.exit(f"tokens: missing from Theme.qml: {', '.join(missing)}")
    return t


def mix(a, b, f):
    return tuple(round(x + (y - x) * f) for x, y in zip(a, b))


def hexc(c, alpha=None) -> str:
    s = "#%02x%02x%02x" % tuple(c)
    return s if alpha is None else s + "%02x" % round(alpha * 255)


def write_or_check(outputs: dict, check: bool, tool: str) -> None:
    """outputs: {Path: text}. Writes them, or with check=True exits 1 if stale."""
    stale = []
    for path, text in outputs.items():
        if check:
            if not path.exists() or path.read_text() != text:
                stale.append(path.relative_to(REPO))
        else:
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text)
            print(f"wrote {path.relative_to(REPO)}")
    if stale:
        print(f"out of date (run plasma/tools/{tool}):", *stale, sep="\n  ")
        sys.exit(1)
