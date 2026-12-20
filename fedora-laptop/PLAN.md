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
  tests, script tests, the Hyprland config, every preview.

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
- Lock screen, Ghostty and the wallpaper default to true black. The shell draws the
  wallpaper (1.0.2): a background layer per screen, unmapped while black, pictures
  cross-faded; the picker lists black, your folder and four bundled OLED wallpapers
  (`dotfiles/wallpapers`, from `tools/wallpapers/gen-wallpapers.py`).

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
A complete `dotfiles/hypr/hyprland.lua` for a fresh laptop, split into modules under
`mono_slate/`. It replaces Fedora's default config (the installer backs that up).
Per-laptop values (panel connector, lid switch name, power key, gesture distances)
are in `mono_slate/settings.lua`; your own additions go in `~/.config/hypr/user.lua`,
loaded last.
- **monitors**: `preferred` mode and `auto` position for the panel and any external
  screen. The panel's scale is `"fit"` (1.0.1): the one of 1, 1.25 … 3 nearest to its
  pixel density over 160 PPI that divides its size exactly, so a 14-inch 2.8K panel gets
  1.5 where Hyprland's `auto` gives 2. Worked out from the monitor's millimetre size when
  the config loads and when the panel is added; `auto` when the size is unknown. External
  screens keep `auto`.
- **input**: tap to click, clickfinger (two fingers right, three middle), natural scroll,
  disable while typing, three-finger drag.
- **gestures** (four fingers, so three-finger drag keeps working):
  - left/right: switch workspace (follows the fingers);
  - up: closes the open panel; with none open, the overview, which follows the
    fingers (phase 4);
  - down: closes the overview (following the fingers), else opens the dashboard;
  - pinch: opens the launcher; pinch again closes it;
  - spread: maximize or restore the window;
  - Super + left/right: take the window to the next or previous workspace;
  - Super + down: close the window.
- **keys**: the desktop's binds and the polish module's, unchanged. Added for the
  laptop: brightness and keyboard light keys (also on the lock screen), the Pause
  media key, Super + P / Super + Shift + P for screenshots on keyboards without
  Print, and Super + O for the overview (phase 4).
- **lid**: closing it with an external screen connected turns the panel off; opening
  turns it back on. With no external screen, closing locks (logind suspends).
- **power key**: opens the session menu instead of switching off at once (a logind
  `handle-power-key` lock held for as long as Hyprland runs); on the lock screen it
  suspends. Without the shell it switches off, as before.
- **autostart**: the shell (falls back to Waybar or SwayNC only when installed),
  hypridle, cliphist, the polkit agent (the shell draws the wallpaper).
- **look**: the desktop polish module folded in (spring motion, sliding workspaces, the
  shell's curves) with OLED settings: black background, opaque windows (inactive ones
  dimmed instead of translucent), no shadows, a dimmer graphite border that
  turns once on focus instead of looping (no redraw every frame on battery), the
  cursor hidden after 3 s, variable refresh only for fullscreen apps. Blur is on with
  the desktop's settings (1.0.1) for windows that ask for it, such as Ghostty's 90 %
  background; Hyprland skips opaque windows. The cursor theme is MONO SLATE's
  (`../dotfiles/icons/MonoSlate`, shared with the desktop: the one file both use), else
  DMZ or Adwaita; hyprcursor is off.
- **scripts** behind the binds, Fedora versions: `mono-slate-capture` (grim, slurp,
  satty or swappy), `mono-slate-record` (wf-recorder; VA-API H.264 or AV1 first, then
  software), and the launcher, clipboard, notification and session entry points with
  fallbacks.

Continuous gestures: Lua `hl.gesture` callbacks (`start`, `update`, `finish`) post
`custom>>mono-slate:gesture:<name>:<phase>:<value>` events on socket2 (`hl.dsp.event`).
The shell reads them with `Hyprland.rawEvent` (`services/Gestures.qml`), so no process
is spawned per frame.

Checks:
- `tools/hypr/extract-api.py` reads Hyprland's source into `hyprland-0.57.2.json`: config
  keys and types, monitor and rule fields, bind options, gesture directions and actions,
  events, and the fields each dispatcher reads.
- `tools/hypr/validate-lua.py` runs the config against a stub `hl` that enforces those
  rules, then presses every bind, swipes and pinches every gesture (with and without an
  external screen) and fires the timers they start.
- `tools/hypr/test-hypr.py` checks what they do: gesture events and progress, the lid,
  the power key, brightness keys, autostart, the scratchpad.
- `tools/test-capture.sh` and `tools/test-wrappers.sh` run the scripts against stubs.

### 4. Overview
macOS Mission Control for Hyprland (`panels/overview`), a window of its own on the
overlay layer, so it covers fullscreen apps:
- four fingers up from the desktop opens it and it follows the fingers: every window
  of the workspace on screen moves from where it is into a grid; let go past the
  threshold and it finishes, short of it and it goes back. Four fingers down closes
  it the same way. Super + O toggles it (`qs ipc call overview toggle`).
- grid (`layout.js`): one scale for every window, so sizes stay comparable; rows follow
  where the windows are; as large as fits, never above 85 %.
- thumbnails: live pictures of the windows (`ScreencopyView` on hyprland-toplevel-export),
  only while it's showing; Settings → Overview can switch them to one still frame each.
- a workspace strip along the top: this monitor's workspaces in miniature (window
  outlines), a red dot on the one shown, and a "new" tile (the first empty workspace).
- pointer: click a window to focus it; middle click or the × that hover shows closes
  it; drag a window onto a workspace to move it there (it shrinks to the tile while
  over one); click a workspace to switch to it (the one on screen closes the overview);
  a click on the background closes.
- keys: arrows or Tab move the selection, Enter focuses, Delete closes the window,
  1-9 and 0 switch workspace, Esc closes.
- true black behind it: an OLED panel switches those pixels off.
- dispatches go through `services/WindowControl.qml`: `hl.dsp` calls with the Lua
  config, the classic dispatchers otherwise; windows by address only, workspaces by
  number or `emptym`.

Checks: `tools/preview/overview-test.js` (the grid, under node), `overview_check.qml`
(following the fingers and settling, which windows show and where, keys, clicks and
drops as dispatches in both config styles, refreshes after window events),
`overview.qml` (open, mid-swipe, dragging, empty, no strip), `test-hypr.py` (Super + O
and every `qs ipc call` a bind makes exists in `ShellIpc.qml`).

### 5. Fedora integration and docs
- `install.sh`:
  - checks packages (`rpm -q`, else the command or file) and prints the `dnf` lines, the
    COPRs (`errornointernet/quickshell`, `scottames/ghostty`) and the fonts to fetch; it
    installs nothing; warns when Hyprland is older than 0.57;
  - links the shell (`~/.config/quickshell/mono-slate`), the scripts (`~/.local/bin`), the
    Hyprland modules, `hypridle.conf`, the Ghostty theme, `starship.toml` and the cursor
    theme (`~/.icons/MonoSlate`); writes `hyprland.lua` (a copy: Hyprland writes an
    example there when it's missing) and `hyprlock.conf` (paths filled in);
  - adds `theme = mono-slate-oled` to Ghostty's config (1.0.1): `config.ghostty`, else
    `config`, else a new `config`; comments out the colour, opacity and other `theme`
    keys in both, after a backup; uninstall puts both back exactly;
  - moves what was there to `~/.local/state/mono-slate-oled/backups/<time>/files/` and
    records every move and placed file in that backup's `manifest`; a rerun leaves what's
    already in place alone;
  - `--check` (what it would do), `--revert` (runs `uninstall.sh`).
- `uninstall.sh` undoes the newest install: removes the links and written files it placed,
  keeps the ones changed since, puts back what was moved, and marks the manifest done, so a
  second run goes back one install further.
- Your values outside the repo: `~/.config/hypr/user_settings.lua` (merged over
  `settings.lua`, one level into `panel` and `gestures`) and `~/.config/hypr/user.lua`
  (loaded last). A mistake in either shows as a config error and the rest still loads.
- hypridle (`dotfiles/hypr/hypridle.conf`, `bin/mono-slate-idle`):
  - 1 min: dim to 10 %, keyboard light off;
  - 2.5 min: screens off;
  - 5 min: lock;
  - 15 min: suspend, on battery only (`mono-slate-idle suspend` reads the battery's status
    in sysfs; on the charger it stays awake);
  - 30 s after a manual lock: screens off (`mono-slate-idle locked-off`);
  - before sleep it locks; after, screens on. DPMS through `hl.dsp.dpms` with the Lua
    config, `dpms` otherwise. Only keys hypridle has had for a while (no `condition_cmd`).
- `tools/probe.sh`: Fedora release, kernel, GPU, panel (connectors, modes, refresh, VRR),
  lid switch, touchpad, backlight and logind brightness, battery, VA-API encoders and
  packages, then the `user_settings.lua` it suggests. No host or user names, serial numbers
  or addresses. Paste it back to tune the defaults.
- README (install, touchpad, Mission Control, keys, power, checks), CHANGELOG (1.0.0).

Checks: `tools/test-idle.sh` (each `mono-slate-idle` mode against stubbed `hyprctl`, `pidof`
and sysfs batteries; `hypridle.conf` uses only known keys, the right timeouts and commands
the helpers accept), `tools/test-install.sh` (in a throwaway home: `--check`, the `dnf`
lines, install, rerun, uninstall and `--revert`, probe against a fake sysfs), and
`test-hypr.py` (`user_settings.lua` overrides).

## Not verified here
Nothing can run on the laptop from this repo's checks. The preview harness renders
the shell against mocks, and the Lua validator stubs `hl`. Everything else needs a
first run on the laptop with `tools/probe.sh`:
- the Fedora package names in `install.sh` (and that `rpm -q` finds them installed);
- the backlight device;
- touchpad gestures (how far the fingers travel: `settings.lua`);
- the lid switch name and the power key lock;
- VA-API encoders for recording;
- logind brightness;
- hypridle's timeline, DPMS through `hyprctl dispatch`, and suspend on battery;
- live thumbnails, and the overview above fullscreen apps and the bar;
- the `"fit"` scale on the real panel (its millimetre size from EDID), Ghostty's blur,
  and the cursor theme in GTK, Qt and XWayland apps;
- the wallpaper layer under Hyprland (background layer, fractional scale, the fade).
