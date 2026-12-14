"""SVG building blocks shared by the Kvantum and Plasma Style generators.

Colours are (rgb, alpha) pairs or None (transparent).
"""
from monoslate_tokens import hexc


class Svg:
    """Collects SVG objects, laying them out on a grid so the file is
    readable in Inkscape. Positions don't affect rendering; Kvantum and
    Plasma draw objects by id."""

    def __init__(self, comment: str):
        self.comment = comment
        self.items = []
        self.x = 0
        self.y = 0
        self.row_h = 0

    def slot(self, w, h):
        if self.x + w > 1200:
            self.x, self.y, self.row_h = 0, self.y + self.row_h + 10, 0
        pos = (self.x, self.y)
        self.x += w + 10
        self.row_h = max(self.row_h, h)
        return pos

    def add(self, text):
        self.items.append(text)

    def text(self):
        w, h = 1200, self.y + self.row_h + 10
        body = "\n".join(self.items)
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" '
                f'viewBox="0 0 {w} {h}">\n'
                f"<!-- {self.comment} -->\n"
                f"{body}\n</svg>\n")


def fill_attr(color):
    """color: None (transparent) or (rgb, alpha)."""
    if color is None:
        return 'fill="#000000" fill-opacity="0"'
    c, a = color
    return f'fill="{hexc(c)}"' + ("" if a >= 1 else f' fill-opacity="{a:g}"')


def ghost(x, y, w, h):
    """Invisible rectangle that fixes an object's bounds."""
    return f'<rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}" fill="#000000" fill-opacity="0"/>'


def rect(x, y, w, h, color):
    if color is None or w <= 0 or h <= 0:
        return ""
    return f'<rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}" {fill_attr(color)}/>'


def corner_path(x, y, f, r, inset, sx, sy):
    """Path of an f×f corner piece whose outer corner is rounded with radius r,
    inset by `inset` from the two outer edges. sx/sy = +1 for the left/top
    corner, -1 for the right/bottom one."""
    def P(u, v):
        return (x + (u if sx > 0 else f - u), y + (v if sy > 0 else f - v))
    ri = max(r - inset, 0)
    sweep = 1 if sx * sy > 0 else 0
    pts = []
    if ri > 0:
        a = P(r, inset)
        b = P(inset, r)
        pts = [f"M{a[0]:g},{a[1]:g}"]
        for p in (P(f, inset), P(f, f), P(inset, f)):
            pts.append(f"L{p[0]:g},{p[1]:g}")
        pts.append(f"L{b[0]:g},{b[1]:g}")
        pts.append(f"A{ri:g},{ri:g} 0 0 {sweep} {a[0]:g},{a[1]:g}Z")
    else:
        pts = [f"M{P(inset, inset)[0]:g},{P(inset, inset)[1]:g}"]
        for p in (P(f, inset), P(f, f), P(inset, f)):
            pts.append(f"L{p[0]:g},{p[1]:g}")
        pts.append("Z")
    return "".join(pts)
