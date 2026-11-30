# Development log

## 2026-11-30: Phase 0 + Phase 1

**Audit**
- Read the audit archive and system report. Findings and decisions are in `PHASE0.md`.
- Pinned the API target to Quickshell **v0.3.2**, the latest guru ebuild. Checked every type, property and function used against the v0.3.2 source tag: PanelWindow, WlrLayershell, BackgroundEffect, Region, Hyprland (`usingLua`, `monitorFor`, workspace `activate()`), SystemTray, Pipewire, Networking, FileView/JsonAdapter, Process/StdioCollector, IpcHandler, SystemClock, and `qs list/kill/-d`.

**Built**
- Core: Config (JSON, live reload, defaults), Theme tokens, Motion tokens (with reduced-motion and speed handling), State.
- Components: Txt, Glyph, Chip (hover/press/focus, wheel accumulation), Meter (dot-matrix segments).
- Services: SystemStats (procfs/sysfs via FileView, adaptive intervals, runtime GPU discovery), Audio (PipeWire), Network (NetworkManager), Caffeine (wraps the existing script).
- Bar:
  - Left: launcher button, workspaces 1–10, window class and title.
  - Centre: Doto clock and date.
  - Right: CPU/RAM/GPU readouts, tray, caffeine, network, volume (scroll to adjust, right-click to mute), notifications button (SwayNC for now).
- Tooling: `bin/mono-slate-shell` (lifecycle and Waybar swap), `install.sh` / `uninstall.sh` (symlink-only, with backup).

**Verification done here** (cloud container, Ubuntu with Qt 6.4. Quickshell can't be built here and no Hyprland session is available)
- `qmllint` (Qt 6.12) syntax pass over all QML: clean.
- Offscreen render against mock Quickshell modules (`tools/preview`) loaded the full bar with no QML warnings. The mocks read real `/proc/stat` and `/proc/meminfo`. This caught and fixed two real bugs:
  1. Duplicate `display` property in `Theme.font`. Font families and pixel sizes are now split into `Theme.font` and `Theme.size`.
  2. Window class label had zero width. A hidden, zero-width `Text` kept a stale `implicitWidth`, so it is now measured with `TextMetrics`.
- `install.sh` / `uninstall.sh` exercised in a throwaway `$HOME`: backup, idempotent re-run and uninstall all behave as intended.

**Not verified yet** (needs the live machine)
- Startup under real Quickshell, layer-shell placement and exclusive zone.
- Hyprland IPC in Lua mode: workspace click, scroll, active title.
- Tray menus (`display()` with `UseQApplication`).
- PipeWire volume and mute; NetworkManager state.
- Caffeine script round trip; BackgroundEffect support in Hyprland 0.57.
- Idle CPU cost of the shell.
