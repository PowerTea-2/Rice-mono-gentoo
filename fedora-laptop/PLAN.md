# MONO SLATE OLED: Fedora laptop edition

A separate copy of the Hyprland MONO SLATE desktop for a Fedora laptop with an
OLED panel and an AMD GPU. Everything for it lives in this directory, and the
Gentoo desktop files outside it stay as they are.

It is a fork of MONO SLATE 1.3.1. Changes made to one copy don't reach the
other.

## Decisions

| Topic | Choice |
|---|---|
| Code | Full copy of the shell (`quickshell/mono-slate`), scripts, dotfiles and preview tooling. |
| Hardware | AMD iGPU (amdgpu), OLED panel on eDP. Panel size, refresh rate and scale are detected, not hardcoded. |
| Bar on OLED | Always visible, guarded against burn-in: true black, contents drift a pixel or two every few minutes, static text dims after idle, hidden over fullscreen. |
| Gestures | macOS-like: four-finger swipes for workspaces, the overview and the dashboard; three-finger drag; four-finger pinch for the launcher and maximize. |
| Hyprland | 0.57.2 with the Lua config. The syntax is checked against its source (`hl.gesture`, `hl.dsp.event`, `hl.config`). |
| Quickshell | 0.3.2, from the `errornointernet/quickshell` COPR (listed in Quickshell's `BUILD.md`). |

## Phases

### 0. Fork
- [x] Copy the shell, `bin/`, the Hyprland, Ghostty and Starship dotfiles, the preview
  harness and the Lua validator into `fedora-laptop/`.
- [x] `tools/preview/check.sh` checks this copy only: lint, name clashes, calendar
  tests, every preview.

### 1. OLED look and burn-in guard
- True-black palette: background and panels `#000000`, cards `#0E0E0E`, hairlines
  `#262626`, text `#E8E8E8` (a touch under white). Opaque surfaces and no blur by
  default; blur costs power and shows nothing over black.
- `oled` settings:
  - **Pixel shift**: the bar's contents and the island move along a small orbit
    (at most 2 px sideways, 1 px up or down) every few minutes.
  - **Idle dim**: after a while without input (Quickshell `IdleMonitor`,
    ext-idle-notify-v1), the bar's static contents dim. Any input brings them back.
  - The bar's hairline is dimmer than on the desktop.
- Hyprland: black background, no logo or splash, the cursor hides after a few
  idle seconds, no blur, no shadows.
- Lock screen, Ghostty and the wallpaper default to true black.

### 2. Laptop services
- **Battery** (Quickshell UPower): bar chip with percentage and charging state. The
  island shows plugging and unplugging, and warns at 15 % and 5 %. The dashboard
  shows time left, rate and battery health.
- **Brightness**: the backlight device is detected (firmware, then platform, then
  raw). Writes go through logind (`SetBrightness`, no root) and fall back to
  `brightnessctl`. The brightness keys show a level in the island, like volume.
  Perceptual steps. Keyboard backlight too, when there is one.
- **Power profiles**: power-profiles-daemon or tuned-ppd (Fedora's default). Systemd
  activates the daemon, so the D-Bus name only has to be activatable. Changing the
  profile shows in the island.
- **Bluetooth** (Quickshell Bluetooth): a dashboard section with power, paired devices
  (connect, disconnect, battery) and discovery.

### 3. Hyprland config (Lua)
A complete `hyprland.lua` for a fresh laptop. It replaces Fedora's default config
(backed up), so it covers everything:
- monitors: `preferred`, `auto` position and scale;
- autostart: the shell, hypridle, the polkit agent;
- input: touchpad with tap to click, clickfinger, natural scroll, disable while typing,
  three-finger drag;
- **gestures**:
  - four-finger left/right: switch workspace (follows the fingers);
  - four-finger up: overview, following the fingers;
  - four-finger down: dashboard (or close the overview);
  - four-finger pinch in: launcher;
  - four-finger pinch out: maximize;
- keys: the desktop's binds, plus brightness, keyboard backlight and media keys;
- lid switch: lock;
- OLED render settings;
- MONO SLATE look: animations and rounding from the desktop polish module, with
  OLED colors.

Continuous gestures: Lua `hl.gesture` callbacks (`start`, `update`, `finish`) post
`custom>>mono-slate:…` events on socket2 (`hl.dsp.event`). The shell reads them with
`Hyprland.rawEvent`, so no process is spawned per frame.

### 4. Overview
macOS Mission Control for Hyprland, in the shell's surface:
- windows of the current workspace fly from their real positions into a grid, following
  the fingers;
- live thumbnails (`ScreencopyView`, hyprland-toplevel-export);
- a workspace strip at the top;
- click a window to focus it; drag a window onto a workspace to move it; close button
  on hover; click a workspace to switch; Esc or a click on empty space closes.

### 5. Fedora integration and docs
- `install.sh` and `uninstall.sh`:
  - check packages with `rpm -q` and print the `dnf` lines (including the COPR) without
    running them;
  - link the shell and scripts;
  - place the Hyprland, hypridle, hyprlock, Ghostty and Starship configs, backing up
    what's there;
  - `--check` and `--revert`.
- hypridle:
  - dim at 1 min;
  - screen off at 2.5 min;
  - lock at 5 min;
  - suspend at 15 min, on battery only.
- `tools/probe.sh`: a report of the laptop (Fedora release, kernel, GPU, panel,
  backlight, touchpad, battery, packages) to paste back.
- README, CHANGELOG.

## Not verified here
Nothing can run on the laptop from this repo's checks. The preview harness renders
the shell against mocks, and the Lua validator stubs `hl`. Everything else needs a
first run on the laptop with `tools/probe.sh`:
- the Fedora package names;
- the backlight device;
- touchpad gestures;
- logind brightness;
- live thumbnails.
