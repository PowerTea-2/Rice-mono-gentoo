# Changelog

MONO SLATE OLED, the Fedora laptop edition. Versions here are its own; it forked from
MONO SLATE 1.3.1 (the desktop's [CHANGELOG](../CHANGELOG.md) covers everything up to there).

## 1.0.1 (2026-12-20)

After the first run on the laptop.

**Fixed**
- Everything but the bar was too big: Hyprland's automatic scale picks 2 on a high-density
  panel. The panel's scale is now `"fit"`, worked out from its pixel density to come out about
  as big as a 1080p desktop screen (1.5 on a 14-inch 2.8K panel). `panel.scale` in
  `user_settings.lua` still takes `"auto"` or a number.
- Ghostty wasn't themed: `install.sh` now adds `theme = mono-slate-oled` to Ghostty's config
  and comments out the colour keys that would override it (backed up; uninstall restores it).
- The Noto fonts check missed fonts installed under other package names; it now looks for the
  font families.
- The mouse cursor wasn't themed.

**Changed**
- Ghostty is see-through like on the desktop: black background at 90 % with blur, Space Mono 11,
  the desktop's padding, no scrollbar, block cursor. Your own config's settings win.
- Hyprland blur is on, with the desktop's settings, for windows that ask for it. Opaque windows
  cost nothing extra.
- New `MonoSlate` cursor theme, shared with the desktop (MONO SLATE 1.3.2), linked to
  `~/.icons/MonoSlate`. Hyprcursor is off.
- `install.sh --check` lists Space Mono with where to get it.

**Tooling**
- Scale checks for 2.8K, 2.5K, 4K and 1080p panels, a second panel, unknown sizes, the lid,
  and your own scale; Ghostty config edits and their undo; the cursor link and theme files.

## 1.0.0 (2026-12-20)

First release, for a Fedora laptop with an OLED panel and an AMD GPU, worked mostly from the
touchpad. Not yet run on the laptop itself: [PLAN.md](PLAN.md#not-verified-here) lists what the
first run has to confirm.

**OLED**
- New "oled" palette, the default: true-black background and panels, opaque surfaces, softer
  text, no blur or shadows. Settings → Appearance → Palette → Slate keeps the desktop's greys.
- Burn-in guard (Settings → OLED care): the bar, the island and the desktop clock move along a
  small orbit (at most 2 px sideways, 1 px up or down) every few minutes, and static text dims
  after a while without input. Level popups still show at full brightness.
- Hyprland, the lock screen and Ghostty (`mono-slate-oled` theme) on black; the cursor hides
  after 3 s; the border turns once on focus instead of looping.

**Touchpad**
- Four-finger gestures: workspaces (left and right), Mission Control (up), dashboard (down),
  launcher (pinch), maximize (spread). Super + four fingers takes the window along or closes it.
  The shell's gestures follow the fingers and finish or go back on release.
- Three-finger drag, tap to click, two- and three-finger clicks, natural scrolling, no touchpad
  while typing.

**Mission Control**
- Every window of the workspace side by side and to scale, with live pictures, and the monitor's
  workspaces along the top. Click to go, middle-click or × to close, drag onto a workspace to
  move. Keys: arrows, Tab, Enter, Delete, 1–0, Esc. Super + O (new) toggles it.
- Settings → Overview: live pictures, workspace strip.

**Laptop**
- Battery: bar chip, dashboard card with time left, rate and health; the island shows plugging
  in and warns at 15 % and 5 %.
- Brightness: perceptual steps through logind (no root), keyboard backlight, island levels.
  Brightness and keyboard light keys work on the lock screen.
- Power profiles (power-profiles-daemon or tuned-ppd) in the bar, dashboard and island.
- Bluetooth section; Wi-Fi joins secured networks with a password prompt.
- Lid: closed with an external screen, the panel turns off; otherwise it locks.
- Power key opens the session menu; on the lock screen it suspends.
- Idle: dim at 1 min, screens off at 2.5, lock at 5, suspend at 15 on battery only. Screens go
  off 30 s after a manual lock. Caffeine holds it off.
- Super + P and Super + Shift + P take screenshots on keyboards without Print (new); the Pause
  media key works (new). The desktop's other binds are unchanged.

**Fedora**
- `install.sh`: checks packages and prints the `dnf` and COPR lines (installs nothing), links
  the shell, scripts and configs, backs up what was there; `--check`, `--revert`.
- `uninstall.sh`: undoes the last install from its manifest, keeping files you changed.
- `~/.config/hypr/user_settings.lua` and `user.lua` for this laptop's values and your own
  additions, outside the repo.
- `tools/probe.sh`: a report of the laptop's panel, lid, touchpad, backlight, battery, encoders
  and packages, with the settings it suggests. No serial numbers or addresses.
- Recording prefers VA-API H.264 or AV1, then software.

**Tooling**
- Hyprland config checked against rules read from Hyprland 0.57.2's source, with every bind,
  gesture and timer exercised (`tools/hypr`).
- Script tests for brightness, caffeine, capture, the wrappers, idle and the installer; logic
  checks for the burn-in guard, laptop services, gestures and Mission Control; previews of every
  surface on black. `tools/preview/check.sh` runs them all.
