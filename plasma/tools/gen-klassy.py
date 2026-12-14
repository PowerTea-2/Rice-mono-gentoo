#!/usr/bin/env python3
"""Generate the MONO SLATE Klassy window decoration preset from the tokens.

Output: plasma/klassy/MonoSlate.klpw, a Klassy 6.7.3 preset file imported with
`klassy-settings -i` and applied with `klassy-settings -w "MONO SLATE"`.

Title bar and title text colours come from the colour scheme's Header set
(gen-colors.py), so this preset only sets shape, buttons, outline and shadow.
It leaves the button layout alone: no KwinButtonsOnLeft/Right keys, so the
user's arrangement in System Settings is kept.

  gen-klassy.py           write the file
  gen-klassy.py --check   exit 1 if it is out of date
"""
import json
import sys

from monoslate_tokens import REPO, load_tokens, rgb, write_or_check

OUT = REPO / "plasma/klassy/MonoSlate.klpw"
KLASSY_VERSION = "6.7.3"
PRESET = "MONO SLATE"

BUTTONS = ["ApplicationMenu", "Close", "ContextHelp", "ExcludeFromCapture", "KeepAbove",
           "KeepBelow", "Maximize", "Menu", "Minimize", "OnAllDesktops", "Shade"]


def both(key: str, active, inactive=None) -> dict:
    return {f"{key}Active": active, f"{key}Inactive": active if inactive is None else inactive}


def preset(t: dict) -> dict:
    accent = list(t["accent"])
    white = [255, 255, 255]
    # Close: icon as the others until hovered, then a red square with a white
    # mark; pressed is the same red at 75 %. JSON arrays are [r,g,b] or
    # [opacity%,r,g,b] (Klassy decodeButtonOverrideColors).
    close = json.dumps({"BackgroundHover": accent, "BackgroundPress": [75] + accent,
                        "IconHover": white, "IconPress": white}, separators=(",", ":"))

    p = {
        # ── Frame ──────────────────────────────────────────────────────
        # No side or bottom borders (KWin keeps an invisible resize area);
        # the outline below is the visible edge, like Hyprland's 2 px border.
        "KwinBorderSize": "None",
        "RoundAllCornersWhenNoBorders": True,
        "DrawBorderOnMaximizedWindows": False,
        "UseTitleBarColorForAllBorders": True,
        "WindowCornerRadius": 6,  # Theme.radius
        "WindowOutlineThickness": 2,
        **both("WindowOutlineStyle", "WindowOutlineCustomColor"),
        "LockWindowOutlineStyleActiveInactive": True,
        # Active: graphite (textMuted); inactive: the hairline border token.
        **both("WindowOutlineCustomColor", rgb(t["textMuted"]), rgb(t["border"])),
        **both("WindowOutlineCustomColorOpacity", 100),
        "LockWindowOutlineCustomColorActiveInactive": False,
        "ColorizeWindowOutlineWithButton": False,
        # Values for the outline styles not in use, kept at Klassy defaults.
        **both("WindowOutlineAccentColorOpacity", 67, 25),
        **both("WindowOutlineAccentWithContrastOpacity", 50, 20),
        **both("WindowOutlineContrastFromColorScheme", True),
        **both("WindowOutlineContrastOpacity", 20),
        **both("WindowOutlineCustomWithContrastOpacity", 40, 25),
        "WindowOutlineShadowColorOpacity": 20,
        # ── Shadow ─────────────────────────────────────────────────────
        **both("ShadowSize", "ShadowLarge", "ShadowMedium"),
        **both("ShadowStrength", 160, 90),
        **both("ShadowColor", "0,0,0"),
        # ── Title bar ──────────────────────────────────────────────────
        "TitleAlignment": "AlignCenterFullWidth",
        "BoldTitle": False,  # kdeglobals WM/activeFont is Noto Sans 10 Medium
        "UnderlineTitle": False,
        "DrawTitleBarSeparator": False,
        "DrawBackgroundGradient": False,
        "MatchTitleBarToApplicationColor": False,
        **both("TitleBarOpacity", 100),
        **both("OverrideTitleBarOpacity", False),
        "OpaqueMaximizedTitleBars": True,
        "ApplyOpacityToHeader": True,
        "BlurTransparentTitleBars": True,
        "TitleBarTopMargin": 3,
        "TitleBarBottomMargin": 3,
        "LockTitleBarTopBottomMargins": True,
        "PercentMaximizedTopBottomMargins": 100,
        "TitleBarLeftMargin": 3,
        "TitleBarRightMargin": 3,
        "LockTitleBarLeftRightMargins": True,
        "TitleSidePadding": 4,
        # ── Buttons: small squares, thin glyphs ────────────────────────
        "ButtonShape": "ShapeSmallRoundedSquare",
        "ButtonCornerRadius": "Custom",
        "ButtonCustomCornerRadius": 3,
        "ButtonIconStyle": "StyleKite",
        "IconSize": "IconSmall",
        "SystemIconSize": "SystemIcon16",
        "BoldButtonIcons": "BoldIconsHiDpiOnly",
        "ScaleBackgroundPercent": 150,
        "ButtonSpacingLeft": 4,
        "ButtonSpacingRight": 4,
        "LockButtonSpacingLeftRight": True,
        "FullHeightButtonSpacingLeft": 0,
        "FullHeightButtonSpacingRight": 0,
        "LockFullHeightButtonSpacingLeftRight": True,
        "FullHeightButtonWidthMarginLeft": 6,
        "FullHeightButtonWidthMarginRight": 6,
        "LockFullHeightButtonWidthMargins": True,
        "CloseFullHeightButtonWidthMarginRelative": 100,
        "IntegratedRoundedRectangleBottomPadding": 0,
        "SpacerButtonWidthRelative": 50,
        # Icons in the title text colour (muted on inactive windows via the
        # scheme's Header][Inactive set); hover is a faint text-coloured square
        # like Kvantum's flat tool buttons.
        **both("ButtonIconColors", "TitleBarText"),
        **both("ButtonIconOpacity", 100),
        **both("ButtonBackgroundColors", "TitleBarText"),
        **both("ButtonBackgroundOpacity", 12),
        "LockButtonColorsActiveInactive": False,
        "ButtonColorsInactiveSameHoverPress": False,
        **both("ButtonStateChecked", "Press"),
        **both("CloseButtonIconColor", "AsSelected"),
        **both("NegativeCloseBackgroundHoverPress", False),
        **both("UseHoverAccent", False),
        **both("AdjustBackgroundColorOnPoorContrast", False),
        **both("PoorBackgroundContrastThreshold", 1.1),
        **both("OnPoorIconContrast", "Nothing"),
        **both("PoorIconContrastThreshold", 1.5),
        **both("VaryColorBackground", "Opaque"),
        **both("VaryColorIcon", "No"),
        **both("VaryColorOutline", "No"),
        **both("VaryColorCloseBackground", "No"),
        **both("VaryColorCloseIcon", "No"),
        **both("VaryColorCloseOutline", "No"),
        "LockButtonBehaviourActiveInactive": True,
        "LockCloseButtonBehaviourActive": True,
        "LockCloseButtonBehaviourInactive": True,
        "UnisonHovering": False,
        "AnimationsEnabled": True,
        "AnimationsSpeedRelativeSystem": 0,
        "ForceColorizeSystemIcons": True,
        "KlassyIconThemeInherits": "breeze",
        "KlassyDarkIconThemeInherits": "breeze-dark",
        **both("ButtonOverrideColorsLockStates", ""),
    }
    for b in BUTTONS:
        p[f"ButtonOverrideColorsActive{b}"] = close if b == "Close" else ""
        p[f"ButtonOverrideColorsInactive{b}"] = close if b == "Close" else ""
    # Visibility per state: icon always; background and outline only on
    # hover/press. Same for the close button.
    for part, normal in (("Icon", True), ("Background", False), ("Outline", False)):
        for prefix in ("Show", "ShowClose"):
            outline = part == "Outline"
            p.update(both(f"{prefix}{part}Normally", normal))
            p.update(both(f"{prefix}{part}OnHover", not outline))
            p.update(both(f"{prefix}{part}OnPress", not outline))
    return p


def value(v) -> str:
    if isinstance(v, bool):
        return "true" if v else "false"
    return str(v)


def klpw(t: dict) -> str:
    out = ["[Klassy Window Decoration Preset File]", f"version={KLASSY_VERSION}", "",
           f"[Windeco Preset {PRESET}]"]
    out += [f"{k}={value(v)}" for k, v in sorted(preset(t).items())]
    return "\n".join(out) + "\n"


def main():
    write_or_check({OUT: klpw(load_tokens())}, "--check" in sys.argv[1:], "gen-klassy.py")


if __name__ == "__main__":
    main()
