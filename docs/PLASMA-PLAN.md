# MONO SLATE for Plasma 6

A re-skin of the stock Plasma desktop. Layouts and behaviour stay as Plasma ships them; every
surface gets the MONO SLATE look. Where Plasma has nothing like a MONO SLATE tool, an existing
Plasma plugin or built-in feature fills the gap. `Theme.qml` stays the single source of truth:
generated files are rebuilt from it, so one change updates both desktops.

Target: Gentoo, OpenRC + elogind, Plasma 6.7 (stable), KDE Gear 26.08.

| # | Phase | Status |
|---|---|---|
| 0 | Packages, profile, backups | ✅ |
| 1 | Colour scheme, fonts, Konsole | ✅ `plasma/install.sh` |
| 2 | Kvantum app style: every QMenu and dialog | ✅ `plasma/install.sh` |
| 3 | Window frames: Klassy preset, border colours | ✅ `plasma/install.sh` |
| 4 | Plasma Style: panel, popups, tooltips, widgets | ✅ `plasma/install.sh` |
| 5 | Top bar and dock mirroring the bar | ✅ `plasma/panel.sh` |
| 6 | Menus and launchers: Super key, KRunner, Alt+Tab | ✅ `plasma/menus.sh` |
| 7 | Global theme: splash, lock screen, logout screen, OSD, SDDM | |
| 8 | Motion: KWin effects and speed | |
| 9 | Tool replacements | |
| 10 | Shortcuts | |
| 11 | Packaging: global theme, `--check` / `--revert` for each part | |
| 12 | Final screenshot pass over every surface | |

## 1. Colours and fonts

- `plasma/tools/gen-colors.py` writes `plasma/color-schemes/MonoSlate.colors` from `Theme.qml`
  and the Konsole scheme from the Ghostty theme. `tools/preview/check.sh` fails if they're stale.
- Window `surface`, views and headers `background`, buttons and tooltips `elevated`.
- Selection is inverted (light bar, dark text), like the launcher's selected row.
- Focus rings and "active" text use the accent. Links use a lighter accent. Negative, neutral and
  positive text use the shell's error, warning and success tokens.
- The accent comes from the scheme. A custom or wallpaper accent is cleared, because Plasma would
  tint the selection with it.
- Fonts: Noto Sans 10 (small 8), Space Mono 10 fixed-width, Doto only in the clock, splash and
  lock screen.
- `~/.config/kdeglobals` is shared with the Hyprland session (hyprqt6engine), and Plasma's GTK
  module regenerates `gtk-3.0/colors.css` and `gtk-4.0/colors.css`. Both sessions end up with the
  same colours.

## 2. Kvantum (`MonoSlate`)

![Kvantum preview: active window, inactive window, menu](preview-kvantum.png)

`plasma/tools/gen-kvantum.py` generates the kvconfig and every SVG object (nine-patch frames,
check boxes, radios, arrows, slider knob) from `Theme.qml`. Objects it doesn't draw fall back to
Kvantum's default theme, so it covers everything a desktop shows. `plasma/tools/kv-preview.sh`
renders a widget gallery offscreen for review.

- Buttons: elevated, hairline border, radius 4; pressed and toggled are inverted.
- Tool buttons flat until hovered; text fields darkest with an accent border on focus.
- Menus: surface, radius 6; the hovered item is the inverted bar with dark text and arrows.
- Item views: translucent hover, inverted selection, grey selection in inactive windows.
- Tabs: no box, accent underline on the active one. Scrollbars: 8 px pill, no groove.
- Check boxes and radios: outlined off, filled light with a dark mark when on.

Styles every QMenu: desktop, panel, widget and taskbar right-click; the window menu; Dolphin; tray
app menus; Kickoff's right-click menus. It also styles file dialogs, polkit, KWallet, System
Settings, Spectacle and Info Center. 6 px radius, 1 px `border` lines, no gradients, inverted
pressed and selected states.

## 3. Window frames

`plasma/tools/gen-klassy.py` writes the Klassy preset `plasma/klassy/MonoSlate.klpw`
("MONO SLATE"). The installer imports it with `klassy-settings -i`, loads it with `-w`, then
switches KWin's decoration to Klassy. Klassy draws its own outline and clips the corners, so the
KDE Rounded Corners effect isn't needed.

- Title bar: `background`, from the scheme's Header colours. Title in Noto Sans 10 Medium,
  centred. Inactive windows get a muted title and icons (`[Colors:Header][Inactive]`).
- No side or bottom borders; KWin keeps an invisible resize area. A 2 px outline is the visible
  edge: graphite (`textMuted`) when active, `border` when inactive, like the Hyprland borders.
- 6 px corners on all four sides, also on the client area.
- Buttons: small 3 px-radius squares, thin Kite glyphs in the title colour, a faint square on
  hover. Close turns accent red with a white mark on hover and press.
- Large soft shadow on the active window, medium on inactive ones.
- The button layout isn't touched: the preset has no button keys, so System Settings keeps yours.

The animated gradient border can't be reproduced in KWin.

## 4. Plasma Style (`MonoSlate`)

![Plasma Style preview: top panel, popup, desktop widget, tooltip, task states](preview-plasmastyle.png)

`plasma/tools/gen-plasmastyle.py` writes `plasma/desktoptheme/MonoSlate/` from `Theme.qml`. It
has no `colors` file, so it follows the MonoSlate colour scheme. `plasma/tools/ps-preview.sh`
renders the frames offscreen the way KSvg draws them.

- Panel: `background` with a hairline. A top panel shows only the hairline underneath, like the
  Quickshell bar; a floating panel gets the full outline and 6 px corners. 88 % opaque when KWin
  blur is on and the panel is set to Adaptive or Translucent, like the bar's `panelOpacity`.
- Popups: `surface`, hairline border, 6 px corners, soft shadow; the heading is `background`
  with a hairline under it.
- Tooltips: `elevated` with a `borderStrong` outline, 4 px corners.
- List highlights (Kickoff, KRunner, tray): a translucent text-coloured tint with a faint
  outline. Plasma keeps the normal text colour on hover, so the inverted bar from the launcher
  isn't possible here.
- Buttons and text fields match the Kvantum ones; focus is an accent outline.
- Task manager: a dotted line on the screen edge marks open windows: grey when running, light
  when focused, red when asking for attention, dim when minimised. Grouped tasks get three dots.
- Pager: outlined desktops, the current one in light grey.
- Everything else (sliders, progress bars, switches, tabs, spinners) comes from Breeze, recoloured
  by the scheme: light fills, accent tab underline.

## 5. Top bar and dock

![Top bar preview: launcher, desktop dots, window title, clock, stats, tray](preview-topbar.png)

![Clock popup: month grid with today, holiday and event dots, agenda](preview-calendar.png)

Four MONO SLATE widgets in `plasma/plasmoids/` (QML, no compiled code) plus stock Kickoff and
System Tray. `plasma/tools/gen-plasmoids.py` writes each widget's `Tokens.qml` and the launcher
icon from `Theme.qml`, `Config.qml` and `Motion.qml`.

| MONO SLATE | Plasma |
|---|---|
| Dot-matrix launcher button | Kickoff with `plasma/icons/mono-slate-launcher.svg`; keeps its shortcut |
| Dot workspaces | `org.monoslate.dots`: KWin virtual desktops |
| Window class + title | `org.monoslate.windowtitle`: active window on this screen |
| Doto clock | `org.monoslate.clock`: Doto time, mono date, the dashboard's month calendar |
| CPU / RAM / GPU | `org.monoslate.stats`: 5-cell meters, red at 90 % |
| Tray, network, volume, bell, caffeine | System Tray with its built-in applets |
| CAPS, recording dot | Keyboard Indicator and Spectacle in the tray |

- Bar: top, 32 px, full width, not floating, 88 % (Translucent), always visible. Two spacers keep
  the clock centred.
- Dots: one per desktop, at least 10 (setting). Wide light bar for the current desktop, grey for
  desktops with windows, hollow for empty ones, red when a window asks for attention. Click
  switches, creating missing desktops up to the one clicked. Scroll steps. Right-click: add,
  remove last, configure.
- Window title: upper-case class, then the title, cut at 420 px (setting); fades on window
  switch. While a panel popup or the desktop has focus the last window stays shown, until it
  closes, minimises or leaves this desktop.
- Clock: time and date formats, week numbers, first weekday and calendar add-ons in its
  settings. The popup is the dashboard's calendar card: today as a light square, dots for
  holidays (red), events (white) and minor items (grey), the selected day's agenda below; arrows,
  ←/→ or the wheel change month, the title or Home returns to today. Events come from Plasma's
  calendar add-ons; Croatian holidays (`hr_hr`) are switched on when no region is set.
- Stats: KSystemStats sensors `cpu/all/usage`, `memory/physical/usedPercent`, `gpu/all/usage`.
  GPU hides itself when there is no sensor; each meter can be turned off.
- Dock: the existing bottom panel keeps only its task manager; it floats, centred, sized to its
  icons, and moves out of the way of windows. Other widgets on it are removed (Kickoff moves to
  the bar).

```bash
plasma/panel.sh --check    # what would change
plasma/panel.sh            # back up, install widgets, build the bar and dock
plasma/panel.sh --revert   # restore the last backup (repeat to step back further)
```

Backups go to `~/.local/state/mono-slate/plasma-backups/panel-*`: the panel layout files, the
holiday region file, the icon and the widgets. The script stops before changing anything if
another panel already sits at the top of the main screen. Plasma's shell restarts once when the
widgets are new or changed. Re-running replaces the earlier MONO SLATE bar.

Tests: `plasma/tools/plasmoid-preview/preview.py` loads each widget offscreen against mocked
Plasma modules (fails on any QML warning) and draws the preview; `plasma/tools/layout-test.js`
runs the layout script against a mock of Plasma's scripting API. Both run in
`tools/preview/check.sh`.

## 6. Menus and launchers

![Window switcher: caption row, thumbnails, current window outlined, dot strip](preview-switcher.png)

- Meta opens KRunner, centred on the screen like the MONO SLATE launcher
  (`krunnerrc [General] FreeFloating=true`). It keeps Alt+Space, Alt+F2 and Search. Its list
  uses the Plasma Style's highlight. The Application Launcher keeps Alt+F1 and the bar button.
  Meta only moves when it's on the Application Launcher and that has another key; if
  kglobalaccel doesn't give it to KRunner, the launcher keeps it.
- Alt+Tab and Alt+\`: `org.monoslate.switcher`, a KWin window switcher
  (`plasma/kwin/tabbox/`, QML, `Tokens.qml` generated like the widgets'). A card on the Plasma
  Style popup frame: `WINDOWS` and `n / total` in mono caps, live thumbnails in the screen's
  shape, the current window outlined in light grey, minimised ones dimmed, a close button on
  hover (red when pointed at), and under them a dot strip like the bar's, the current window a
  wide bar. Up to 85 % of the screen wide and 60 % high, scrolling past that. Arrow keys move,
  a click switches.
- Right-click menus get the Kvantum look (phase 2); what's in them stays as Plasma ships it. The
  desktop-menu trim and Dolphin service menus planned here were dropped: they change behaviour,
  not looks.
- Overview and Desktop Grid follow the colour scheme and Plasma Style; nothing to add.

```bash
plasma/menus.sh --check    # current switcher, KRunner position and shortcuts, what would change
plasma/menus.sh            # back up, install the switcher, centre KRunner, move Meta
plasma/menus.sh --revert   # undo the last run (repeat to step back further)
```

Backups go to `~/.local/state/mono-slate/plasma-backups/menus-*`: the three settings and two
shortcuts it changes, plus copies of `kwinrc` and `krunnerrc`. Undo puts back only those settings
and shortcuts and removes the switcher, so other changes made since stay. KWin keeps a loaded
switcher until it restarts, so an updated switcher shows after the next login.

Tests: `preview.py` loads the switcher against a mocked KWin model (keys, wrap-around, dots,
close, click, empty and 50-window cases) and draws the preview; `plasma/tools/menus-test.sh` runs
`menus.sh` against stand-ins for KWin, kglobalaccel and the config tools. Both run in
`tools/preview/check.sh`.

## 7. Global theme `org.monoslate.desktop`

Splash (Doto dot-matrix logo), lock screen (port of the hyprlock design), logout screen (port of
the session menu, L E U R S keys), OSD (port of the OSD card), default panel layout. SDDM theme
from the same lock-screen QML.

## 8. Motion

Animation speed matched to the Motion tokens. Scale for window open/close, Sliding popups, Slide
for desktop switching, light blur. Wobbly, Magic Lamp and Dim Inactive off.

## 9. Tool replacements

| MONO SLATE | Plasma |
|---|---|
| Launcher, calculator, actions | KRunner |
| Clipboard history | Klipper |
| Wallpaper picker | Wallpaper settings, slideshow, "Next wallpaper" |
| Night light | Night Light |
| Caffeine | Battery applet "block sleep" |
| hypridle | PowerDevil |
| Game mode | gamemode; fullscreen games bypass compositing on Wayland; DND |
| Scratchpad | Ghostty quick terminal or Yakuake |
| Dashboard | Desktop or panel widgets: sensors, weather, media, calendar |
| Dot mascot / visualiser | Small widget reusing `Mascot.qml` |
| Session menu, lock | Themed logout screen, kscreenlocker |

## Limits

No animated gradient border. The Overview layout is fixed. libadwaita apps only partly follow
the colours. System Settings and Discover change style, not layout.
