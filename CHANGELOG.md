# Changelog

## 1.3.2 (2026-12-20)

**New: cursor theme**
- `MonoSlate`, an XCursor theme in the shell's style: white arrow with a black outline, red for
  links, no-go and the crosshair centre, an animated dot ring for busy. 26 shapes under 70 CSS
  and X11 names, sizes 24 to 96, falling back to Adwaita.
- `install.sh` links it to `~/.icons/MonoSlate`; `uninstall.sh` removes the link.
- The polish module sets `XCURSOR_THEME=MonoSlate`, size 24, and turns hyprcursor off, only when
  the link exists. `hyprctl setcursor MonoSlate 24` applies it without logging out.

**Tooling**
- `tools/cursors/gen-cursors.py` builds the theme (PySide6); `--sheet` renders a preview.
- `tools/cursors/test-cursors.py`: file format, every size, animation frames, hotspots, links,
  required names, libXcursor loading by theme name, and that a rebuild matches the files.
- The Lua checker knows `hl.env` and the `cursor` options; the preview check validates the polish
  module with and without the theme linked.

## 1.3.1 (2026-12-18)

**Fixed**
- The island's levels, track, player controls and panels sat on the bar as separate cards, each
  with its own border over the bar's. Below the bar the island is now part of the bar's outline:
  one fill and one hairline, curved joins where it leaves the strip, like the notification drawer.
  The pill's outline fades as it grows out and comes back as it returns.

**Changed**
- While the island is wider than at rest, the window title shortens to make room. On a narrow
  screen, a side of the bar the island reaches fades out until it shrinks back.
- Where the island would run into the open notification drawer, it stays its own card.
- Over a fullscreen window, levels and track changes hang from the screen's top edge.
- When the bar slides back after fullscreen, the resting pill reappears once the bar is in place.

**Tooling**
- Island logic check: the outline follows the island (levels, dashboard, track, peek), the
  joins ramp in, the drawer collision, fullscreen, and the bar's sides on a narrow screen.

## 1.3.0 (2026-12-16)

**New: island layout** (the new default; Settings → Bar → Style → Classic restores 1.2)
- The clock in the middle of the bar is a dynamic island. One shape, on a spring, morphs into:
  - the volume, microphone or Caps Lock level;
  - a track change;
  - the player controls (hover for a moment; **Peek on hover** switch);
  - the launcher, dashboard and session menu, which grow out of it and shrink back.
  Repeated volume steps make it bounce. The pointer on it holds a level.
- At rest it carries the recording timer (click stops the recording), and while a player plays,
  the album art and spectrum.
- Clicks: at rest → Dashboard: Overview; on a level → Audio; on a track or the controls → Media.
  Middle-click plays or pauses.
- Notifications hang from the bar's right end as one piece with it, in a drawer that grows and
  shrinks with the popups. The bell opens the notification center in the same drawer.
- Workspaces: the active marker stretches as it travels between dots.
- Over a fullscreen window the bar slides away and the surface unmaps (direct scanout stays on).
  Activity and notifications still show. A maximized window is not fullscreen.
- New layer namespaces: `mono-slate-surface` and `mono-slate-bar-zone`.

**Tooling**
- Island logic check: views and priorities, hold, per-screen panels, fullscreen detection, drawer
  geometry, spring overshoot. Renders of 12 island states. `GRAB_MS` sets the preview grab delay.

## 1.2.0 (2026-12-15)

**Fixed**
- Notification popups stayed up until clicked whenever the app set its own timeout. Quickshell
  hands over that timeout in milliseconds (its docs say seconds); it was multiplied by 1000, so
  5 s became about 83 minutes. Popups now time out as the app asks, kept between 2 and 60 s
  (5 s when the app doesn't say).
- Songs changing one after another stacked a popup each. A new notification now replaces older ones
  from the same app that say the same thing: same stack tag, a player's next track (matched
  against MPRIS), or identical text (shown once, `×N`).
- A popup removed under the pointer could stay "hovered" and never time out.
- Popups waiting past the on-screen limit timed out unseen; they now wait for a slot.
- The unread count counted every arrival, replacements included; it now counts the history. The
  bell's count turned red for any critical notification in history; now only for an unread one.

**New**
- Settings → Notifications: **Use apps' timeouts**, **Track popups**.
- Notification mouse: right-click hides a popup without its action, middle-click dismisses.
  Middle-click on the bell, Super+Ctrl+N (polish module), `mono-slate-notify hide` or
  `ipc call notifications hidePopups` hides all popups (SwayNC too). Cards show their age and
  repeat count.
- Launcher: web search as the last row (or `?query`), `launcher.webSearch`, default DuckDuckGo.
- Night light schedule (Settings → OSD & Display): on/off at set times, manual changes hold
  until the next switch time, missed switch times caught up at start.

**Tooling**
- Logic checks for notifications, launcher rows and the night light schedule.

## 1.1.0 (2026-12-08)

**New**
- Game mode: animations, blur, shadows and gaps off via `hyprctl eval`, popups held; restored
  with `hyprctl reload`. Overview tile, bar chip, Super+G, `ipc call gamemode toggle`.
- Launcher actions: type 2+ letters to get lock, suspend, power, toggles, wallpapers, clipboard,
  dashboard and settings rows alongside apps. Power actions go through the session menu.
- Wallpaper picker: launcher thumbnail grid of the waypaper folder, applied via waypaper (awww
  fallback). Super+B, `ipc call launcher wallpapers`.
- Per-app volume and mute in Dashboard → Audio.
- Recordings list in Dashboard → Media: open, move to trash, open folder.
- Scratchpad chip in the bar, always shown: toggles the scratchpad or launches it. Other special
  workspaces get a chip while they exist.
- Do Not Disturb tile in the Overview.

**Fixed**
- Dashboard header: the settings gear could overlap the date. Gear moved to the far right; the
  month shortens when space is tight.
- Power → Lock now used `loginctl lock-session`, which did nothing without hypridle running. It now
  runs the session lock command.

**Tooling**
- Preview harness renders the wallpaper grid and launcher action rows (33 views).

## 1.0.0 (2026-12-03)

First complete release for Gentoo + Hyprland 0.57 (Lua config) + Quickshell 0.3.2.

**Shell**
- Bar: launcher button, dot-matrix workspaces, active window class and title, Doto clock,
  CPU/RAM/GPU readouts, optional visualiser strip, tray, recording indicator, Caps Lock chip,
  caffeine, network, volume, notification bell.
- Launcher: fuzzy app search with frecency, calculator, `>command`, clipboard history mode with
  image thumbnails (Super+V).
- Dashboard: Overview (user, toggles, telemetry, weather, calendar with Croatian holidays,
  observances and vdirsyncer/khal events, network, storage, media), Audio, Network, Media,
  Power, Display (night light via hyprsunset), System.
- Notifications: popups with countdown, notification center, Do Not Disturb.
- OSD for volume, microphone, track changes and Caps Lock.
- Session menu with confirmation on destructive actions.
- Settings window for every option in `settings.json`.
- Dot, the dot-matrix mascot, driven by a cava visualiser.
- Optional desktop clock.

**System integration** (each opt-in, with backup and `--revert`)
- Start at login with automatic Waybar fallback.
- Hyprland polish module: animated graphite border, shared motion curves, extra binds.
- Keybind scripts for the launcher, clipboard, session menu, media and notifications.
- hyprlock theme, Ghostty and Starship themes.
- Legacy retirement script and full rollback guide (`docs/ROLLBACK.md`).

**Tooling**
- Offscreen preview harness with mock Quickshell modules; `tools/preview/check.sh` lints all QML,
  checks for type-name clashes, runs the calendar unit tests and renders 34 views, failing on any
  QML warning.
- `tools/hypr/validate-lua.py` checks the Hyprland module against the 0.57.2 Lua rules.
- `tools/soak.sh` for CPU and memory soak tests.
