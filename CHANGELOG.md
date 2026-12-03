# Changelog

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
