# Phase 0: audit and plan

Source: `MONO_SLATE_FULL_AUDIT.tar.gz` and `SYSTEM_REPORT.txt`, generated 2026-11-30.
The live system was **not** inspected. Items marked **verify live** still need checking on the machine.

## System facts that drive decisions

| Area | Finding | Consequence |
|---|---|---|
| Quickshell | **Not installed.** guru has `gui-apps/quickshell-0.3.2` (`~amd64`). | Target the **Quickshell 0.3.2** API. All APIs used were checked against the v0.3.2 source tag. |
| Qt | 6.11.3. `dev-qt/qtwayland` is **not** installed. | The ebuild pulls `qtwayland` in. No other Qt additions are needed. |
| Hyprland | 0.57.2 with the native **Lua** config (`hl.*`). | Quickshell 0.3.2 detects Lua mode (`Hyprland.usingLua`). Dispatches use `hl.dsp.focus({ workspace = … })`. |
| Monitor | `HDMI-A-1`, 1920×1080 at 179.96 Hz, scale 1, reserved top 32 px (Waybar). | The bar is 32 px by default, so swapping bars causes no layout jump. No monitor names are hardcoded. |
| GPU | amdgpu: `edge`, `junction`, `mem`, `PPT`, `fan1`. | `gpu_busy_percent` and `mem_info_vram_*` come from sysfs. The card path is discovered at runtime. |
| CPU temp | `k10temp` `Tctl` only (no per-CCD). | Tctl goes into the dashboard (Phase 3). |
| Memory | 16 GB, zram0 4 GB swap, `zram-init` service. | The dashboard will read zram stats from `/sys/block/zram0/mm_stat`. |
| Audio | PipeWire + WirePlumber. Devices: Arctis Nova 7, HyperX DuoCast. | Uses native `Quickshell.Services.Pipewire`, no `wpctl` subprocesses. |
| Network | NetworkManager (OpenRC service), wired. | Uses native `Quickshell.Networking` over D-Bus. |
| Brightness | No `brightnessctl` or `ddcutil`. The monitor is on HDMI. | The Display section shows information only. DDC/CI brightness would need `ddcutil` plus `i2c-dev`, and is deferred until you approve the dependency. |
| Night light | `gui-apps/hyprsunset` is installed. | Phase 3 night-light toggle. |
| Bluetooth | No hardware, but autostart launches `blueman-applet`. | Not exposed. Autostart left untouched. |
| SwayOSD | Package installed. The audit checked for `swayosd`, but the binaries are `swayosd-server` / `swayosd-client`. | **Verify live:** `command -v swayosd-server`. The "missing" report is probably a false negative. |
| Caffeine | `~/.config/waybar/scripts/caffeine-toggle.sh` (elogind-inhibit supervisor, PID file, flock). | The shell **calls this script** (`status` / `toggle`). No reimplementation, and Waybar and the shell stay in sync. |
| Fonts | Doto is referenced by Waybar/Hyprlock/SwayNC configs. Noto and Symbols Nerd Font are installed. | **Verify live:** `fc-list : family \| grep -i doto`. |
| `~/.local/bin` | Not on `PATH` (no `.bashrc` / `.bash_profile` entry). | Docs and binds use absolute paths, matching the existing scripts. |
| Profile | `desktop/plasma`, Plasma still installed. | Irrelevant to the shell. KDE config files are ignored. |

## Dependency decision

One new package, which you need to approve before installing:

```
# /etc/portage/package.accept_keywords/91-mono-slate-quickshell
gui-apps/quickshell ~amd64

# /etc/portage/package.use/91-mono-slate-quickshell
# greetd/i3 integrations are unused on this system.
gui-apps/quickshell -greetd -i3
```

Then run `emerge -av gui-apps/quickshell`. Review the pulled-in deps, which are expected to include `dev-qt/qtwayland`, `dev-cpp/cli11` and `dev-cpp/cpptrace`.

Nothing else is required for Phases 1–3. Rejected options:

- **C++ plugin for telemetry.** `FileView` reads procfs/sysfs asynchronously with no subprocess, so it isn't needed.
- **lm_sensors subprocess polling.** hwmon sysfs is read directly instead.
- **A custom daemon.** Every integration maps to an existing service: PipeWire, NetworkManager, elogind, MPRIS, SNI, or the freedesktop notifications bus.

## Architecture

```
quickshell/mono-slate/
├── shell.qml            entry: one Bar per screen (Variants over Quickshell.screens)
├── ShellIpc.qml         `qs -c mono-slate ipc call shell …` (reload, caffeine, diagnostics)
├── core/                Config (JSON) · Theme (tokens) · Motion (durations/curves) · State
├── components/          Txt · Glyph · Chip · Meter
├── services/            SystemStats · Audio · Network · Caffeine
└── panels/bar/          Bar (layer surface) · BarContent (layout) · modules
```

- **Configuration:** `~/.config/mono-slate/settings.json` lives outside the shell directory and is created with defaults on first run. It is live-reloaded on edit. Every value has a default and numeric values are clamped by `Theme` / `Motion`.
- **Dependency direction:** `panels → components → core` and `panels → services → core`. `core` imports nothing internal.
- **Overlays:** `State.overlay` holds at most one open overlay. The launcher, dashboard and session panels register here in later phases.
- **Telemetry:** `SystemStats.fast` selects the per-second intervals while a consumer is visible, otherwise the idle interval (5 s). GPU polling stops entirely when there is no amdgpu device.
- **Blur:** `BackgroundEffect` (ext-background-effect-v1) is requested on the bar. **Verify live** whether Hyprland 0.57 implements it. If it doesn't, the request is a no-op and the bar stays readable at 0.88 opacity. The alternative is a Hyprland layer rule on namespace `mono-slate-bar`, added to the Lua config only after confirming the 0.57 Lua layer-rule syntax.

## Keybind plan

Phase 1 adds **no** binds and changes none. Planned additions, each in its own phase and documented when added:

| Phase | Bind | Action | Conflict check |
|---|---|---|---|
| 2 | `Super + E` | Native launcher (replaces `wofi --show drun`) | Same key, deliberate replacement |
| 3 | `Super + Space` | Unified panel | Free in `keybinds.lua` |
| 4 | `Super + N` / `Super + Shift + N` | Notification centre / DND | Same keys, replacing swaync-client |
| 5 | `Super + M` | Session interface | Same key, replacing wlogout |

## Roadmap status

- [x] Phase 0: audit, plan, dependency decision
- [x] Phase 1: core shell + top bar (live-tested 2026-11-30)
- [x] Phase 2: launcher (live-tested 2026-11-30)
- [x] Phase 3: unified dashboard / control center (live-tested 2026-11-30)
- [x] Phase 4: notifications + OSD (live-tested 2026-11-30)
- [x] Phase 5: session + settings (session live-tested; settings awaiting live run)
- [x] Phase 6: migration (live-tested at login 2026-11-30)
- [x] Phase 7: polish (lock screen, blur coverage, reduced motion, dedupe, legacy retirement; 60-min soak: +2.1 MiB/h, 5 % of one core under use; idle 0.44 %, 198 MiB flat)
