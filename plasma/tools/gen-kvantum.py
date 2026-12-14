#!/usr/bin/env python3
"""Generate the MonoSlate Kvantum theme (kvconfig + SVG) from MONO SLATE tokens.

Kvantum draws every Qt widget from named SVG objects: nine pieces per widget
state (interior + eight frame pieces), plus single-object indicators. Here the
objects are generated as flat shapes from the shell's palette, so the theme
tracks Theme.qml exactly. Objects not drawn here fall back to Kvantum's default
theme; every widget a desktop shows is covered below.

Outputs:
  plasma/kvantum/MonoSlate/MonoSlate.kvconfig
  plasma/kvantum/MonoSlate/MonoSlate.svg

  gen-kvantum.py           write the files
  gen-kvantum.py --check   exit 1 if they are out of date
"""
import sys

from monoslate_tokens import REPO, hexc, load_tokens, mix, write_or_check
from svgkit import Svg, corner_path, fill_attr, ghost, rect

OUT = REPO / "plasma/kvantum/MonoSlate"
SIDES = ("top", "bottom", "left", "right")


def ninepatch(svg, name, f, fill=None, border=None, bw=1, r=0, sides=None):
    """Interior `name` and frame pieces `name-top` … `name-bottomright`.

    fill/border: None or (rgb, alpha). With r > 0 the border is uniform.
    With r == 0, `sides` may give a per-side border {side: ((rgb, a), width)}.
    """
    if sides is None:
        sides = {s: (border, bw) for s in SIDES} if border else {}
    W = 20
    ox, oy = svg.slot(W + 2 * f, W + 2 * f)

    svg.add(f'<g id="{name}">{ghost(ox + f, oy + f, W, W)}{rect(ox + f, oy + f, W, W, fill)}</g>')

    def side_w(s):
        return sides[s][1] if s in sides and sides[s][0] else 0

    # Edges.
    for s in SIDES:
        bwid = side_w(s)
        bc = sides[s][0] if bwid else None
        if s == "top":
            x, y, w, h = ox + f, oy, W, f
            parts = rect(x, y, w, bwid, bc) + rect(x, y + bwid, w, h - bwid, fill)
        elif s == "bottom":
            x, y, w, h = ox + f, oy + f + W, W, f
            parts = rect(x, y + h - bwid, w, bwid, bc) + rect(x, y, w, h - bwid, fill)
        elif s == "left":
            x, y, w, h = ox, oy + f, f, W
            parts = rect(x, y, bwid, h, bc) + rect(x + bwid, y, w - bwid, h, fill)
        else:
            x, y, w, h = ox + f + W, oy + f, f, W
            parts = rect(x + w - bwid, y, bwid, h, bc) + rect(x, y, w - bwid, h, fill)
        svg.add(f'<g id="{name}-{s}">{ghost(x, y, w, h)}{parts}</g>')

    # Corners.
    for cname, (vs, hs, sx, sy, cx, cy) in {
        "topleft": ("top", "left", 1, 1, ox, oy),
        "topright": ("top", "right", -1, 1, ox + f + W, oy),
        "bottomleft": ("bottom", "left", 1, -1, ox, oy + f + W),
        "bottomright": ("bottom", "right", -1, -1, ox + f + W, oy + f + W),
    }.items():
        parts = ""
        if r > 0:
            if border:
                parts += f'<path d="{corner_path(cx, cy, f, r, 0, sx, sy)}" {fill_attr(border)}/>'
                # Re-cover the inside with the fill (or cut it out when there's none).
                if fill:
                    parts += f'<path d="{corner_path(cx, cy, f, r, bw, sx, sy)}" {fill_attr(fill)}/>'
                else:
                    outer = corner_path(cx, cy, f, r, 0, sx, sy)
                    inner = corner_path(cx, cy, f, r, bw, sx, sy)
                    parts = f'<path d="{outer}{inner}" fill-rule="evenodd" {fill_attr(border)}/>'
            elif fill:
                parts += f'<path d="{corner_path(cx, cy, f, r, 0, sx, sy)}" {fill_attr(fill)}/>'
        else:
            vb, hb = side_w(vs), side_w(hs)
            parts += rect(cx, cy, f, f, fill)
            if vb:
                yy = cy if sy > 0 else cy + f - vb
                parts += rect(cx, yy, f, vb, sides[vs][0])
            if hb:
                xx = cx if sx > 0 else cx + f - hb
                parts += rect(xx, cy, hb, f, sides[hs][0])
        svg.add(f'<g id="{name}-{cname}">{ghost(cx, cy, f, f)}{parts}</g>')


def element(svg, base, f, r, states, bw=1):
    """states: {state: (fill, border)}; state '' gives an unsuffixed object."""
    for st, (fill, border) in states.items():
        ninepatch(svg, f"{base}-{st}" if st else base, f, fill, border, bw, r)


def single(svg, oid, size, inner):
    """A single object of `size` (w, h); inner(x, y) returns its SVG."""
    w, h = size
    x, y = svg.slot(w, h)
    svg.add(f'<g id="{oid}">{ghost(x, y, w, h)}{inner(x, y)}</g>')


def chevron(direction, color, s=10, sw=1.5):
    """Chevron pointing `direction` inside an s×s box."""
    def inner(x, y):
        c = s / 2
        d = s * 0.22
        pts = {
            "down": [(c - 2 * d, c - d), (c, c + d), (c + 2 * d, c - d)],
            "up": [(c - 2 * d, c + d), (c, c - d), (c + 2 * d, c + d)],
            "right": [(c - d, c - 2 * d), (c + d, c), (c - d, c + 2 * d)],
            "left": [(c + d, c - 2 * d), (c - d, c), (c + d, c + 2 * d)],
        }[direction]
        d_attr = "M" + " L".join(f"{x + px:g},{y + py:g}" for px, py in pts)
        return (f'<path d="{d_attr}" fill="none" stroke="{hexc(color)}" stroke-width="{sw}" '
                'stroke-linecap="round" stroke-linejoin="round"/>')
    return inner


def plus_minus(kind, color, s=10, sw=1.5):
    def inner(x, y):
        c = s / 2
        d = f"M{x + 2:g},{y + c:g} L{x + s - 2:g},{y + c:g}"
        if kind == "plus":
            d += f" M{x + c:g},{y + 2:g} L{x + c:g},{y + s - 2:g}"
        return (f'<path d="{d}" fill="none" stroke="{hexc(color)}" stroke-width="{sw}" '
                'stroke-linecap="round"/>')
    return inner


def build_svg(t):
    S = Svg("MONO SLATE Kvantum theme. Generated by plasma/tools/gen-kvantum.py "
            "from quickshell/mono-slate/core/Theme.qml. Do not edit by hand.")
    bg, surf, elev, subtle = t["background"], t["surface"], t["elevated"], t["subtle"]
    border, strong = t["border"], t["borderStrong"]
    text, t2, tm, tdis, accent = t["text"], t["textSecondary"], t["textMuted"], t["textDisabled"], t["accent"]
    white = (255, 255, 255)

    def c(col, a=1.0):
        return (col, a)

    # Buttons (push buttons, combo boxes): elevated, 1 px border, radius 4.
    # Pressed and toggled are inverted, like the shell's active tiles.
    element(S, "button", 4, 4, {
        "normal": (c(elev), c(border)),
        "focused": (c(subtle), c(strong)),
        "pressed": (c(text), c(text)),
        "toggled": (c(text), c(text)),
    })
    ninepatch(S, "button-default", 4, c(elev), c(strong), 1, 4)
    single(S, "button-default-indicator", (8, 8), lambda x, y: "")

    # Tool buttons: flat until hovered.
    element(S, "tbutton", 4, 4, {
        "normal": (None, None),
        "focused": (c(text, 0.08), None),
        "pressed": (c(text), None),
        "toggled": (c(text), None),
    })

    # Text fields: darkest surface; accent border when focused.
    element(S, "lineedit", 4, 4, {
        "normal": (c(bg), c(border)),
        "focused": (c(bg), c(accent)),
    })

    # Menus and their items. Hover is the inverted bar from the launcher.
    element(S, "menu", 6, 6, {"normal": (c(surf), c(border))})
    element(S, "menuitem", 3, 3, {
        "normal": (None, None),
        "focused": (c(text), None),
        "pressed": (c(text), None),
        "toggled": (c(text), None),
    })
    element(S, "menubaritem", 3, 3, {
        "normal": (None, None),
        "focused": (c(text, 0.08), None),
        "pressed": (c(text), None),
        "toggled": (c(text), None),
    })
    single(S, "menuitem-separator", (20, 9), lambda x, y: rect(x, y + 4, 20, 1, c(border)))

    # Item views: translucent hover, inverted selection, grey when the
    # window is inactive (text there stays light).
    element(S, "itemview", 3, 3, {
        "normal": (None, None),
        "focused": (c(text, 0.08), None),
        "pressed": (c(text), None),
        "toggled": (c(text), None),
        "toggled-inactive": (c(strong), None),
    })

    # Tabs: no box; the active tab gets the accent underline.
    for st, (fill, line) in {
        "normal": (None, None),
        "focused": (c(text, 0.06), None),
        "pressed": (None, c(accent)),
        "toggled": (None, c(accent)),
    }.items():
        ninepatch(S, f"tab-{st}", 2, fill, sides={"bottom": (line, 2)} if line else {})
    element(S, "tabframe", 1, 0, {"normal": (None, c(border))})
    for st, col in {"normal": t2, "focused": text, "pressed": text, "disabled": tdis}.items():
        def x_mark(x, y, col=col):
            return (f'<path d="M{x + 3:g},{y + 3:g} L{x + 9:g},{y + 9:g} M{x + 9:g},{y + 3:g} '
                    f'L{x + 3:g},{y + 9:g}" stroke="{hexc(col)}" stroke-width="1.5" '
                    'stroke-linecap="round" fill="none"/>')
        single(S, f"tab-close-{st}", (12, 12), x_mark)

    # Generic frames, group boxes, tooltips, focus ring.
    element(S, "common", 1, 0, {"normal": (None, c(border))})
    element(S, "group", 6, 6, {"normal": (None, c(border))})
    element(S, "tooltip", 4, 4, {"normal": (c(elev), c(strong))})
    element(S, "focus", 2, 2, {"": (None, c(accent))})

    # Headers of item views: surface with a bottom hairline, hairline separators.
    for st, fill in {"normal": surf, "focused": subtle, "pressed": subtle}.items():
        ninepatch(S, f"header-{st}", 1, c(fill), sides={"bottom": (c(border), 1)})
    single(S, "header-separator", (1, 20), lambda x, y: rect(x, y + 4, 1, 12, c(border)))

    # Progress bars: pill groove, light fill.
    element(S, "progress", 3, 3, {"normal": (c(subtle), None)})
    element(S, "progress-pattern", 3, 3, {"normal": (c(text), None)})

    # Sliders: thin groove, light filled part, round handle.
    element(S, "slider", 2, 2, {"normal": (c(border), None), "toggled": (c(text), None)})
    for st, (col, ring) in {"normal": (text, None), "focused": (white, None),
                            "pressed": (white, accent), "disabled": (tdis, None)}.items():
        def knob(x, y, col=col, ring=ring):
            out = f'<circle cx="{x + 8:g}" cy="{y + 8:g}" r="7" fill="{hexc(col)}"/>'
            if ring:
                out += (f'<circle cx="{x + 8:g}" cy="{y + 8:g}" r="6.5" fill="none" '
                        f'stroke="{hexc(ring)}" stroke-width="1"/>')
            return out
        single(S, f"slidercursor-{st}", (16, 16), knob)
    single(S, "slider-tick", (5, 1), lambda x, y: rect(x, y, 5, 1, c(tm)))

    # Scrollbars: an 8 px pill with no groove, brighter on hover/drag.
    for st, col in {"normal": strong, "focused": tm, "pressed": t2}.items():
        ninepatch(S, f"scrollbarslider-{st}", 4, None, c(col), 4, 4)
    element(S, "scrollgroove", 0 + 1, 0, {"normal": (None, None)})
    for st in ("normal", "focused", "pressed"):
        single(S, f"scrollgrip-{st}", (8, 8), lambda x, y: "")

    # Check boxes and radio buttons (16 px).
    def box(stroke=None, fill=None, mark=None, mark_col=None):
        def inner(x, y):
            out = ""
            if fill:
                out += f'<rect x="{x + 1:g}" y="{y + 1:g}" width="14" height="14" rx="3" fill="{hexc(fill)}"/>'
            if stroke:
                out += (f'<rect x="{x + 1.75:g}" y="{y + 1.75:g}" width="12.5" height="12.5" rx="2.5" '
                        f'fill="none" stroke="{hexc(stroke)}" stroke-width="1.5"/>')
            if mark == "check":
                out += (f'<path d="M{x + 4.5:g},{y + 8.2:g} L{x + 7:g},{y + 10.7:g} L{x + 11.5:g},{y + 5.5:g}" '
                        f'fill="none" stroke="{hexc(mark_col)}" stroke-width="1.8" '
                        'stroke-linecap="round" stroke-linejoin="round"/>')
            elif mark == "dash":
                out += rect(x + 4.5, y + 7.25, 7, 1.5, c(mark_col))
            return out
        return inner

    def ring(stroke=None, fill=None, dot=None):
        def inner(x, y):
            out = ""
            if fill:
                out += f'<circle cx="{x + 8:g}" cy="{y + 8:g}" r="7" fill="{hexc(fill)}"/>'
            if stroke:
                out += (f'<circle cx="{x + 8:g}" cy="{y + 8:g}" r="6.25" fill="none" '
                        f'stroke="{hexc(stroke)}" stroke-width="1.5"/>')
            if dot:
                out += f'<circle cx="{x + 8:g}" cy="{y + 8:g}" r="3" fill="{hexc(dot)}"/>'
            return out
        return inner

    for st, (edge, on) in {"normal": (tm, text), "focused": (text, white),
                           "pressed": (text, white), "disabled": (tdis, tdis)}.items():
        single(S, f"checkbox-{st}", (16, 16), box(stroke=edge))
        single(S, f"checkbox-checked-{st}", (16, 16), box(fill=on, mark="check", mark_col=bg))
        single(S, f"checkbox-tristate-{st}", (16, 16), box(fill=on, mark="dash", mark_col=bg))
        single(S, f"radio-{st}", (16, 16), ring(stroke=edge))
        single(S, f"radio-checked-{st}", (16, 16), ring(fill=on, dot=bg))

    # Arrows for combo boxes, spin boxes, headers, menus and tool buttons.
    arrow_cols = {"normal": t2, "focused": text, "pressed": bg, "toggled": bg, "disabled": tdis}
    for d in ("up", "down", "left", "right"):
        for st, col in arrow_cols.items():
            single(S, f"arrow-{d}-{st}", (10, 10), chevron(d, col))
    for kind in ("plus", "minus"):
        for st, col in arrow_cols.items():
            single(S, f"arrow-{kind}-{st}", (10, 10), plus_minus(kind, col))
    # Tree branches: right when collapsed (plus), down when expanded (minus).
    for st, col in {"normal": tm, "focused": text, "pressed": text, "disabled": tdis}.items():
        single(S, f"tree-plus-{st}", (10, 10), chevron("right", col))
        single(S, f"tree-minus-{st}", (10, 10), chevron("down", col))
    # Submenu arrows; dark on the hovered (light) item.
    for d in ("left", "right"):
        for st, col in {"normal": t2, "focused": bg, "disabled": tdis}.items():
            single(S, f"menuitem-{d}-{st}", (10, 10), chevron(d, col))

    # Toolbars and splitters: no handles, hairline separators.
    single(S, "toolbar-separator", (4, 20), lambda x, y: rect(x + 1.5, y + 3, 1, 14, c(border)))
    single(S, "toolbar-handle", (8, 8), lambda x, y: "")
    for st in ("normal", "focused", "pressed"):
        single(S, f"splitter-grip-{st}", (16, 16), lambda x, y: "")
    for st in ("normal", "focused"):
        single(S, f"sizegrip-{st}", (13, 13), lambda x, y: "")

    return S.text()


def build_kvconfig(t):
    bg, surf, elev, subtle = (hexc(t[k]) for k in ("background", "surface", "elevated", "subtle"))
    strong = hexc(t["borderStrong"])
    text, t2, tm, tdis = (hexc(t[k]) for k in ("text", "textSecondary", "textMuted", "textDisabled"))
    link = hexc(mix(t["accent"], (255, 255, 255), 0.25))
    dark = hexc(mix(t["background"], (0, 0, 0), 0.3))

    def colors(normal, focus=None, press=None, toggle=None, **extra):
        d = {"text.normal.color": normal, "text.focus.color": focus or normal,
             "text.press.color": press or normal, "text.toggle.color": toggle or normal}
        d.update({k.replace("_", "."): v for k, v in extra.items()})
        return d

    def frame(n, el=None, interior=None, **extra):
        d = {"frame": "true" if n else "false"}
        if n:
            d.update({"frame.top": n, "frame.bottom": n, "frame.left": n, "frame.right": n})
        if el:
            d["frame.element"] = el
        if interior is False:
            d["interior"] = "false"
        elif interior:
            d.update({"interior": "true", "interior.element": interior})
        d.update(extra)
        return d

    inverted = colors(text, text, bg, bg)
    sections = {
        "%General": {
            "author": "MONO SLATE",
            "comment": "Charcoal and one red accent. Generated from the MONO SLATE shell tokens.",
            "composite": "true",
            "translucent_windows": "false",
            "blurring": "false",
            "popup_blurring": "false",
            "menu_shadow_depth": 0,
            "tooltip_shadow_depth": 0,
            "shadowless_popup": "true",
            "animate_states": "true",
            "alt_mnemonic": "true",
            "left_tabs": "false",
            "center_normal_tabs": "false",
            "attach_active_tab": "false",
            "embedded_tabs": "false",
            "joined_inactive_tabs": "false",
            "group_toolbar_buttons": "false",
            "spread_progressbar": "true",
            "progressbar_thickness": 6,
            "textless_progressbar": "false",
            "spread_menuitems": "false",
            "menu_separator_height": 9,
            "submenu_overlap": 0,
            "scroll_width": 8,
            "scroll_min_extent": 36,
            "scroll_arrows": "false",
            "transient_scrollbar": "false",
            "slider_width": 4,
            "slider_handle_width": 16,
            "slider_handle_length": 16,
            "tickless_slider_handle_size": 16,
            "check_size": 16,
            "center_toolbar_handle": "true",
            "toolbar_separator_thickness": 4,
            "slim_toolbars": "false",
            "toolbutton_style": 0,
            "small_icon_size": 16,
            "large_icon_size": 32,
            "button_icon_size": 16,
            "toolbar_icon_size": 22,
            "layout_spacing": 4,
            "layout_margin": 6,
            "combo_as_lineedit": "true",
            "combo_menu": "true",
            "combo_focus_rect": "false",
            "square_combo_button": "false",
            "inline_spin_indicators": "true",
            "vertical_spin_indicators": "false",
            "groupbox_top_label": "true",
            "fill_rubberband": "false",
            "merge_menubar_with_toolbar": "true",
            "menubar_mouse_tracking": "true",
            "click_behavior": 0,
            "dialog_button_layout": 0,
            "tooltip_delay": -1,
            "submenu_delay": 250,
            "no_window_pattern": "true",
            "remove_extra_frames": "true",
            "tree_branch_line": "false",
        },
        "GeneralColors": {
            "window.color": surf, "base.color": bg, "alt.base.color": surf,
            "button.color": elev, "light.color": strong, "mid.light.color": subtle,
            "dark.color": dark, "mid.color": elev, "shadow.color": "#000000",
            "highlight.color": text, "inactive.highlight.color": strong,
            "tooltip.base.color": elev, "tooltip.text.color": text,
            "text.color": text, "window.text.color": text, "button.text.color": text,
            "disabled.text.color": tdis,
            "highlight.text.color": bg, "inactive.highlight.text.color": text,
            "link.color": link, "link.visited.color": t2,
            "progress.indicator.text.color": bg, "progress.inactive.indicator.text.color": bg,
        },
        "Hacks": {
            "respect_darkness": "true",
            "transparent_ktitle_label": "true",
            "transparent_dolphin_view": "false",
            "transparent_menutitle": "true",
            "normal_default_pushbutton": "true",
            "iconless_pushbutton": "false",
            "iconless_menu": "false",
            "no_selection_tint": "true",
            "tint_on_mouseover": 0,
            "disabled_icon_opacity": 60,
            "blur_translucent": "false",
            "centered_forms": "false",
            "kcapacitybar_as_progressbar": "true",
            "middle_click_scroll": "false",
            "single_top_toolbar": "false",
        },
        "PanelButtonCommand": {
            **frame(4, "button", "button"),
            "indicator.element": "arrow", "indicator.size": 10,
            **inverted,
            "text.shadow": "false", "text.margin": "true", "text.iconspacing": 6,
            "text.margin.top": 3, "text.margin.bottom": 3,
            "text.margin.left": 8, "text.margin.right": 8,
            "min_height": 28,
        },
        "PanelButtonTool": {
            "inherits": "PanelButtonCommand",
            **frame(4, "tbutton", "tbutton"),
            "text.margin.left": 4, "text.margin.right": 4, "min_height": 0,
        },
        "ToolbarButton": {**frame(4, "tbutton", "tbutton"), **inverted},
        "ToolbarComboBox": {**frame(4, "button", "button"), **inverted},
        "ToolbarLineEdit": {**frame(4, "lineedit", "lineedit")},
        "Dock": {"inherits": "PanelButtonCommand", "frame": "false", "interior": "false",
                 **colors(text)},
        "DockTitle": {"inherits": "PanelButtonCommand", "frame": "false", "interior": "false",
                      **colors(t2, text), "text.bold": "false"},
        "IndicatorSpinBox": {"inherits": "PanelButtonCommand", "frame": "false",
                             "interior": "false", "indicator.element": "arrow",
                             "indicator.size": 10, **colors(text)},
        "RadioButton": {"inherits": "PanelButtonCommand", "frame": "false",
                        "interior": "true", "interior.element": "radio", **colors(text)},
        "CheckBox": {"inherits": "PanelButtonCommand", "frame": "false",
                     "interior": "true", "interior.element": "checkbox", **colors(text)},
        "Focus": {**frame(2, "focus", False)},
        "GenericFrame": {**frame(1, "common", False), **colors(text)},
        "LineEdit": {"inherits": "PanelButtonCommand", **frame(4, "lineedit", "lineedit"),
                     **colors(text), "text.margin.left": 6, "text.margin.right": 6},
        "DropDownButton": {"inherits": "PanelButtonCommand", "indicator.element": "arrow-down"},
        "IndicatorArrow": {"indicator.element": "arrow", "indicator.size": 10},
        "ToolboxTab": {"inherits": "PanelButtonCommand", **colors(t2, text, bg, bg)},
        "Tab": {"inherits": "PanelButtonCommand", **frame(2, "tab", "tab"),
                "indicator.element": "tab", "indicator.size": 12,
                **colors(tm, text, text, text),
                "text.margin.top": 4, "text.margin.bottom": 4,
                "text.margin.left": 10, "text.margin.right": 10, "min_height": 0},
        "TabFrame": {"inherits": "PanelButtonCommand", **frame(1, "tabframe", False)},
        "TabBarFrame": {"inherits": "GenericFrame", "frame": "false", "interior": "false"},
        "TreeExpander": {"inherits": "PanelButtonCommand", "frame": "false",
                         "interior": "false", "indicator.element": "tree", "indicator.size": 10},
        "HeaderSection": {"inherits": "PanelButtonCommand", **frame(1, "header", "header"),
                          "indicator.element": "arrow", "indicator.size": 10,
                          **colors(t2, text, text, text),
                          "text.margin.top": 3, "text.margin.bottom": 3,
                          "text.margin.left": 6, "text.margin.right": 6, "min_height": 0},
        "SizeGrip": {"indicator.element": "sizegrip"},
        "Toolbar": {"inherits": "PanelButtonCommand", "frame": "false", "interior": "false",
                    "indicator.element": "toolbar", "indicator.size": 4, **colors(text)},
        "Slider": {"inherits": "PanelButtonCommand", **frame(2, "slider", "slider")},
        "SliderCursor": {"inherits": "PanelButtonCommand", "frame": "false",
                         "interior": "true", "interior.element": "slidercursor"},
        "Progressbar": {"inherits": "PanelButtonCommand", **frame(3, "progress", "progress"),
                        **colors(text), "text.bold": "false", "min_height": 0},
        "ProgressbarContents": {"inherits": "PanelButtonCommand",
                                **frame(3, "progress-pattern", "progress-pattern")},
        "ItemView": {"inherits": "PanelButtonCommand", **frame(3, "itemview", "itemview"),
                     **colors(text, text, bg, bg), "text.toggle.inactive.color": text,
                     "text.press.inactive.color": text,
                     "text.margin.top": 2, "text.margin.bottom": 2,
                     "text.margin.left": 4, "text.margin.right": 4, "min_height": 0},
        "Splitter": {"inherits": "PanelButtonCommand", "frame": "false", "interior": "false",
                     "indicator.element": "splitter-grip", "indicator.size": 16},
        "Scrollbar": {"inherits": "PanelButtonCommand", "indicator.element": "arrow",
                      "indicator.size": 8},
        "ScrollbarGroove": {"inherits": "PanelButtonCommand", "frame": "false",
                            "interior": "true", "interior.element": "scrollgroove"},
        "ScrollbarSlider": {"inherits": "PanelButtonCommand", **frame(4, "scrollbarslider", False),
                            "indicator.element": "scrollgrip", "indicator.size": 8,
                            "min_height": 0},
        "Menu": {"inherits": "PanelButtonCommand", **frame(6, "menu", "menu"),
                 **colors(text), "text.margin": "false"},
        "MenuItem": {"inherits": "PanelButtonCommand", **frame(3, "menuitem", "menuitem"),
                     "indicator.element": "menuitem", "indicator.size": 10,
                     **colors(text, bg, bg, bg),
                     "text.margin.top": 3, "text.margin.bottom": 3,
                     "text.margin.left": 6, "text.margin.right": 6, "min_height": 0},
        "MenuBar": {"inherits": "PanelButtonCommand", "frame": "false", "interior": "false",
                    **colors(text)},
        "MenuBarItem": {"inherits": "PanelButtonCommand", **frame(3, "menubaritem", "menubaritem"),
                        **colors(text, text, bg, bg),
                        "text.margin.top": 2, "text.margin.bottom": 2,
                        "text.margin.left": 6, "text.margin.right": 6, "min_height": 0},
        "TitleBar": {"inherits": "PanelButtonCommand", "frame": "false", "interior": "false",
                     **colors(tm, text)},
        "ComboBox": {"inherits": "PanelButtonCommand"},
        "GroupBox": {"inherits": "GenericFrame", **frame(6, "group", False),
                     **colors(t2), "text.bold": "false"},
        "ToolTip": {"inherits": "GenericFrame", **frame(4, "tooltip", "tooltip"),
                    **colors(text), "text.margin.top": 3, "text.margin.bottom": 3,
                    "text.margin.left": 6, "text.margin.right": 6},
        "Window": {"interior": "false", "frame": "false"},
        "Dialog": {"inherits": "Window"},
        "WindowTranslucent": {"inherits": "Window"},
        "DialogTranslucent": {"inherits": "Window"},
    }

    out = ["# MONO SLATE Kvantum theme. Generated by plasma/tools/gen-kvantum.py",
           "# from quickshell/mono-slate/core/Theme.qml. Do not edit by hand.", ""]
    for name, keys in sections.items():
        out.append(f"[{name}]")
        out += [f"{k}={v}" for k, v in keys.items()]
        out.append("")
    return "\n".join(out)


def main():
    t = load_tokens()
    write_or_check({OUT / "MonoSlate.kvconfig": build_kvconfig(t),
                    OUT / "MonoSlate.svg": build_svg(t)},
                   "--check" in sys.argv[1:], "gen-kvantum.py")


if __name__ == "__main__":
    main()
