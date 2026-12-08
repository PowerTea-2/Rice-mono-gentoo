# MONO SLATE vs. Caelestia: feature gaps

Compared against `caelestia-dots/shell` `modules/` (cloned 2026-11-30). Caelestia is a functional
reference only. Every item below gets a MONO SLATE-native design, and nothing is copied (assets
included: Caelestia's `bongocat.gif` / `kurukuru.gif` are not used).

## Already covered

| Caelestia | MONO SLATE |
|---|---|
| Bar: workspaces, active window, clock, tray, status icons | Bar (dot-matrix workspaces, title, Doto clock, telemetry, tray, status) |
| Dashboard: resources, performance tab, media tab | Dashboard: Overview, System, Media |
| Bar popouts: audio, network | Dashboard Audio / Network sections (opened from the bar) |
| Launcher: apps, actions, calculator | Launcher: fuzzy apps, frecency, calculator, `>command` |
| Notifications + sidebar dock | Popups + notification center, DND |
| OSD | OSD (volume, mic, track) |
| Session menu | Session menu (confirm on destructive actions) |
| Utilities: idle inhibit | Caffeine (existing elogind supervisor) |
| Nexus (settings app) | Settings window |

## Missing, worth building (small things that make it feel finished)

| # | Caelestia has | MONO SLATE take | Cost / dependencies |
|---|---|---|---|
| 1 ✅ | Bongo cat GIF that plays with music (dashboard media) | **Original dot-matrix mascot**: a small Nothing-style glyph creature drawn on a dot grid that idles when nothing plays and moves to the beat when music plays. Driven by the visualiser below, not a GIF. | No new dependencies |
| 2 ✅ | Audio visualiser (cover + desktop background) | **Dot-matrix visualiser** from `cava` (installed). Shown in the Media section and the overview media card, and optionally as a thin strip in the bar while playing. Runs only while visible and playing. | cava (installed) |
| 3 ✅ | Calendar (dashboard) | **Month grid** in the overview: Doto numerals, today as a filled dot, ←/→ month. | None |
| 4 ✅ | Recording card + recording list | **Recording indicator** in the bar while `recording-toggle` runs (red dot + elapsed time; click stops it, using the same script). A Recordings list in the dashboard (open / delete). Indicator in 1.0, list in 1.1. | None (uses the existing script and pidfile) |
| 5 ✅ | Wallpaper picker in launcher | **Wallpaper launcher mode** (Super+B): thumbnail grid of the waypaper folder, applied through waypaper (awww fallback). | None (awww and waypaper installed) |
| 6 ✅ | (clipboard is a separate tool) | **Clipboard mode** in the launcher on Super+V: cliphist history with search and image thumbnails, replacing the wofi picker (same keybind, opt-in). | None (cliphist installed) |
| 7 ✅ | User avatar + greeting | Avatar from `~/.face` (if present) in the dashboard header, with name and uptime. | None |
| 8 ✅ | Desktop clock (background) | Optional **Doto desktop clock** on the wallpaper layer, off by default. | None |
| 9 ✅ | Lock-status (caps lock) indicator | Caps-lock chip in the bar plus an OSD card. | None |
| 10 ✅ | Weather (dashboard, lock) | Optional weather card via Open-Meteo (no API key). | **Network calls to a third-party service**, needs your OK |

## Added in 1.1 (beyond the list above)

| Caelestia has | MONO SLATE take |
|---|---|
| Game mode | Animations/blur/shadows/gaps off via `hyprctl eval`, popups held, restored with `hyprctl reload` |
| Launcher actions | Action rows (power, toggles, panels) mixed into app results |
| Per-app volume mixer | Dashboard → Audio stream sliders |
| Special workspace indicator | Bar chip per special workspace, click toggles |

## Deliberately not adopting

| Caelestia | Why not |
|---|---|
| Material You schemes and variants from the wallpaper | Conflicts with the fixed monochrome identity |
| Custom lock screen | Hyprlock stays, per the spec. A token-aligned hyprlock theme is a possible later polish item. |
| Lyrics | Needs an online lyrics service, and is visual noise against "without the noise" |
| Window info / previews | Low value for the cost |
| Area picker | Existing `slurp`-based capture scripts already work |
| Rounded screen corners / drawers | Geometric, not bubbly |
