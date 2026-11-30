# MONO SLATE

*Technology, without the noise.*

A Quickshell desktop shell for Gentoo + Hyprland: layered charcoal surfaces, dot-matrix
details, restrained red accent.

**Status:** Phase 1 (core shell and top bar). Waybar, Wofi, SwayNC, SwayOSD and Wlogout
remain in place. See [`docs/PHASE0.md`](docs/PHASE0.md) for the audit, plan and roadmap, and
[`docs/DEVLOG.md`](docs/DEVLOG.md) for what was built and tested.

![Top bar preview](docs/preview-bar.png)

*The preview is rendered offscreen against mock Quickshell modules (`tools/preview`). It is not a live screenshot.*

## Requirements

- `gui-apps/quickshell` 0.3.2 from guru (see the dependency note in `docs/PHASE0.md`)
- Fonts: Doto, Noto Sans, Noto Sans Mono, Symbols Nerd Font Mono
- Hyprland ≥ 0.57 (Lua config), PipeWire/WirePlumber, NetworkManager

## Install

```bash
git clone https://github.com/PowerTea-2/rice-mono-gentoo ~/src/rice-mono-gentoo
```

```bash
~/src/rice-mono-gentoo/install.sh --check
```

```bash
~/src/rice-mono-gentoo/install.sh
```

`install.sh` only creates two symlinks and backs up anything already at those paths:

| Link | Target |
|---|---|
| `~/.config/quickshell/mono-slate` | `quickshell/mono-slate/` |
| `~/.local/bin/mono-slate-shell` | `bin/mono-slate-shell` |

It does not edit Hyprland config, stop Waybar or install packages.

## Try it

```bash
~/.local/bin/mono-slate-shell use-quickshell
```

This starts MONO SLATE and stops Waybar.

## Roll back

```bash
~/.local/bin/mono-slate-shell use-waybar
```

This stops MONO SLATE and starts Waybar. To remove everything:

```bash
~/src/rice-mono-gentoo/uninstall.sh
```

Uninstalling removes only the symlinks and keeps `~/.config/mono-slate/settings.json`. Backups made by
`install.sh` are in `~/.local/state/mono-slate/backups/<timestamp>/`. Move them back by hand
if you want them.

Nothing is added to Hyprland autostart in Phase 1. After a reboot the session comes up
with Waybar exactly as before.

## Configure

`~/.config/mono-slate/settings.json` is created on first run and reloaded live on save.
Missing keys fall back to defaults. Sections: `appearance`, `typography`, `animation`,
`bar`, `telemetry`, `behavior`. See `quickshell/mono-slate/core/Config.qml` for every key
and its default.

## Diagnose

```bash
~/.local/bin/mono-slate-shell diag
```

This prints the PID, uptime, config state, telemetry mode and sample ages, the GPU device, audio, network and caffeine.

```bash
~/.local/bin/mono-slate-shell log
```

This follows the Quickshell log.

## Bar interactions

| Element | Action |
|---|---|
| Dot-matrix button | Launcher (`wofi --show drun` until Phase 2) |
| Workspace dot | Click to focus. Scroll to cycle through existing workspaces. |
| Tray icon | Left: activate. Right: menu. Middle: secondary. Scroll: forwarded to the app. |
| Coffee | Caffeine toggle (existing elogind script) |
| Volume | Click: pavucontrol. Right-click: mute. Scroll: ±5 %. |
| Bell | SwayNC panel (until Phase 4) |

Keyboard: all existing Hyprland binds are unchanged.
