# Development log

## 2026-12-18: 1.3.1: island joins the bar

User report: the dashboard opened from the island looked stacked, not morphed. The island drew its
own rounded card with its own border on top of the bar strip, and the bar's hairline met it in
T-junctions.

**Path.**
- `BarShape` takes the island's live rectangle (`islandX`, `islandWidth`, `islandHang`) and draws
  the part below the strip into the same fill and hairline as the strip and the drawer:
  - a concave fillet on each side where it leaves the strip;
  - rounded bottom corners.
- Radii clamp to the hang, so the bump grows out of the strip from nothing:
  - fillet `min(radius + 4, hang / 2, width / 4)`;
  - corner `min(island radius, hang − fillet, width / 2)`.
- Hairline points sit 0.5 px inside the fill. The corner radius has a 0.5 px floor so the inset
  arc never inverts.
- While nothing hangs (under 0.5 px), the island's segment is parked at x = −64, off screen, so
  the hairline has no blips at the rest position.
- Island geometry includes its scale (`transformOrigin: Top`).

**Hand-off.**
- The pill's own `Rectangle` fades over the first 8 px of hang (`join`), so the outline takes over
  without a double border.
- The hang follows the island's opacity, so it retracts with the island over fullscreen.
- A gate turns the join off (animated, `Motion.small`) when the island plus its fillets would reach
  the open drawer. The island then shows as its own card.
- The resting pill stays hidden until the bar has slid back from fullscreen, so it never joins a
  sliding strip.

**Bar modules.**
- `BarContent` gets the island's live edges (`centerLeft`/`centerRight`) and its rest edges. The
  window title's width follows the live edge.
- The left or right row fades only when the island is wider than at rest and reaches it. At
  760 px the tray already overlaps the resting pill, so fading on any overlap hid it at rest.
- The rest edges use the same rounding as the island's `x`. Without it, the live edge ran 0.46 px
  past the rest edge at rest; the check now allows 1 px.

**Blur.** The island's blur `Region` uses per-corner radii: the top corners keep the pill radius,
the bottom ones follow the outline's corner once joined. `topLeftRadius` and the other per-corner
properties were verified in the Quickshell 0.3.2 source (`core/region.hpp`).

**Checks.** `island_check.qml` now checks that the outline matches the island for levels, the
dashboard, a track and the peek, plus:
- at rest, nothing hangs;
- the joins ramp in during the spring;
- the hidden pill over fullscreen doesn't touch the outline, and a level over fullscreen hangs from
  the top edge;
- a launcher next to the drawer joins, and a 1100 px drawer blocks the join;
- at 760 px the session menu hides both sides, and they come back when it closes.

Known limits, as with the drawer: the fillet areas aren't blurred and aren't in the input mask.

## 2026-12-16: 1.3 live result

- User report: the island layout works live. That includes click-through outside the shapes:
  without it, the full-screen surface would block every window.
- Not confirmed one by one yet:
  - keyboard focus in hosted panels;
  - unmapping over a fullscreen game;
  - blur on the morphing shapes;
  - idle CPU.

## 2026-12-16: 1.3: dynamic island

**Shape.**
- One full-screen layer surface per screen (`mono-slate-surface`, Overlay layer, exclusion
  Ignore) draws the bar strip, the island and the notification drawer.
- A separate 1 px window (`mono-slate-bar-zone`, Top layer, empty input mask) reserves the bar's
  space.
- The input mask is the union of the bar strip, the island and the drawer, so the rest of the
  screen stays click-through.
- While a panel is open, the mask is the whole surface and a click outside closes the panel.
- Blur is requested per shape, with the shape's corner radius.
- Verified in the Quickshell 0.3.2 source:
  - `Region` (child regions are united; per-corner radii);
  - an empty mask sets `WindowTransparentForInput`;
  - setting `exclusiveZone` switches the exclusion mode to Normal.

**Strip and drawer.** One `Shape` path (curve renderer):
- the bar strip continues into the drawer's right edge;
- a convex rounded bottom-left corner;
- a concave fillet where the drawer meets the bar.

Both radii shrink with the drawer, so it grows out of the bar from nothing.

**Motion.**
- The island's width, height and radius are `SpringAnimation`s. The tuning was simulated against
  Qt's stepper (16 ms):
  - growing uses spring 4 and damping 0.33: 90 % in about 160 ms, about 4 % overshoot, settled in
    about 0.5 s;
  - shrinking uses damping 0.44, latched when the target changes, so the pill never undershoots
    its rest size.
- The animation speed setting scales spring by 1/s² and damping by 1/s.
- Contents fade in with how close the shape is to its target. Replaced contents fade out in 90 ms.
- Workspace marker: its two edges are separate springs. The leading edge is fast and firm, the
  trailing edge slower and bouncier, so the marker stretches and catches up.

**Fullscreen.**
- Hyprland's `fullscreen` event also fires for maximize, so a fullscreen window is detected from
  the workspace's `hasFullscreen` plus a toplevel whose Wayland state is fullscreen.
- Over a fullscreen window, the surface unmaps unless something transient shows, so the Overlay
  layer doesn't block direct scanout.

**Panels.**
- The launcher, dashboard and session menu contents are hosted in the island.
- One screen builds them ahead of time (async Loaders). The others build them on first use.
- `ShellState.overlayScreen` records the focused screen when a panel opens. It holds a `"-"`
  sentinel while closed, because ShellState's own `onOverlayChanged` runs after the bindings that
  read it (notifier endpoints are LIFO). Without the sentinel, a panel opening on another screen
  flashed for one frame on the previous one.
- The classic layout (bar + panel windows) is unchanged and loads only when selected.

**Checked.**
- `island_check.qml` covers:
  - fullscreen detection (fullscreen vs maximized, missing Wayland info);
  - layout switch;
  - view priority (panel > level/track > peek > clock), startup arming, hold on hover;
  - panels replacing a transient; settings excluded; per-screen panels;
  - the peek setting; bar reveal over fullscreen;
  - drawer per screen, geometry and clamps; center marks read and hides popups;
  - spring overshoot under 7 % with contents arriving, and no undershoot on collapse.
- The undershoot check caught damping 0.40 (pill dipped 2.2 px below rest); now 0.44.
- `check.sh`: 52 checks green, no QML warnings.

**Needs a live check.**
- Input mask and click-through.
- Keyboard focus for hosted panels.
- Unmapping over a real fullscreen game.
- Blur regions on the morphing shapes.
- Idle CPU with the surface mapped.

## 2026-12-15: 1.2: notification timeouts, replacing, small additions

**Root cause: popups never timed out.** Quickshell 0.3.2's `Notification.expireTimeout` is
documented as seconds, but `NotificationServer` stores the raw D-Bus value (`expire_timeout`,
milliseconds) unchanged (`src/services/notifications/notification.cpp`, `updateProperties`). The
shell multiplied it by 1000, so any app that set a timeout (`notify-send -t 5000`, players,
scripts) got minutes or hours; only -1 (server default) used the 5 s. Now: ms as given (a value
under 100 can only be seconds), clamped to 2–60 s; 0 ("never") is honoured only with action
buttons, since web pages (`requireInteraction`) and Electron apps (`timeoutType: 'never'`) ask for
it with nothing to press.

**Stacked track notifications.** Players that don't reuse `replaces_id` send a new notification
per track. A new entry now supersedes older entries from the same app when they share a stack tag
hint, both name the track a player is on (summary/body vs `MprisPlayer.trackTitle`, rechecked for
4 s since a player may notify before its MPRIS metadata changes), or have identical text (folded
with a repeat count). Replaced notifications are closed with reason Expired.

**Also fixed**: hover stuck on a card destroyed under the pointer; overflow popups timing out
unseen; unread count counting replacements; `NotificationEntry.created` was a binding to `_time`,
so it moved on every replacement.

**Added**: right/middle-click on cards, hide-all (bell middle-click, Super+Ctrl+N via
`mono-slate-notify hide`, IPC `hidePopups`), age and `×N` on center cards, launcher web search row
(`xdg-open`, template must be http(s)), night light schedule (acts once per switch time, catches
up after downtime; the last switch time acted on is kept in settings.json so a manual change holds
across restarts; checks deferred with `Qt.callLater` so a settings file read in is seen whole:
`FileView::updateState` emits `loaded` before the adapter is filled, and fills it one property
at a time).

**Checked**: `notify_check.qml`, `launcher_check.qml`, `schedule_check.qml` (the key assertions
mutation-tested: timeout unit, slot wait, track replacement, repeats, arrival time, right-click,
schedule guard and switch-time maths); `check.sh` green; shellcheck on `mono-slate-notify`;
`validate-lua.py` on polish.lua (Super+Ctrl+N was free in the audited binds).

## 2026-12-08: 1.1 sweep

Compared against Caelestia again and added what fits without new dependencies.

**Added**
- Game mode. Verified in Hyprland 0.57.2 source: `hyprctl eval` runs Lua, `hl.config` takes nested
  tables, `configreloaded` fires only on reload. Turning off runs `hyprctl reload` rather than
  restoring saved values, so the user's config stays the source of truth. Re-applied after a reload
  and at shell start.
- Launcher actions, wallpaper grid (GridView, 320×180 async thumbnails), per-app volume
  (PipeWire streams bound only while Dashboard → Audio is open), recordings list (`find -printf`,
  refreshed on open and after a recording stops), special-workspace chips (`activespecial` event).

**Fixed**
- Power → Lock now: `loginctl lock-session` relies on hypridle; it now uses the session lock command.

**Checked**
- `check.sh`: lint, name clashes, calendar tests, 33 renders, no QML warnings. shellcheck clean.
  `validate-lua.py` ok with the new Super+B / Super+G binds (both free in the audited keybinds).

## 2026-12-03: 1.0 sweep

Rendered and reviewed all 34 views, re-read the services for polling and animation cost, ran shellcheck over every script.

**Fixed**
- Recording indicator could miss a recording started after login. Quickshell's FileView watches the file *and its folder*, and inotify can't watch a folder that doesn't exist yet, so a missing `~/.local/state/mono-slate` meant no watch. The folder is now created first. Verified against `src/io/fileview.cpp`.
- Window title crossfaded on every title change (terminals and browsers retitle constantly). It now crossfades only when focus moves to another window.
- Reverse-DNS window classes are shortened (`com.mitchellh.ghostty` → `GHOSTTY`).

**Optimised**
- Caffeine: the status script was forked every 10 s for the shell's lifetime. The shell now watches the script's PID file and re-checks only on change, plus a 60 s fallback.
- Recording dot: the continuous 60 fps pulse is now a 1 Hz REC blink on the seconds tick.
- No infinite animations remain. Canvases repaint only on data change while visible.

**Polish**
- The night-light slider is warm only while night light is on, and its colour change is animated.
- Settings → About shows the version. `ShellState.version` is 1.0.0.
- Comments in `polish.lua` now cover the cost of the looping border animation and the `"once"` alternative. Also removed an unused local.

**Tooling and docs**
- `tools/preview/calendar-test.js` holds the iCalendar/holiday unit tests, run by `check.sh`. The check's file loops no longer split paths.
- Shellcheck reports no warnings for `bin/`, the install scripts or `tools/`.
- Added `CHANGELOG.md`. Updated the README status and install table, and `FEATURE-GAPS.md`.

Left for after 1.0: a recordings list in the dashboard and a wallpaper picker mode.


## 2026-12-02: Hyprland polish, clipboard, recording/Caps Lock, calendar events

- `dotfiles/hypr/mono_slate/polish.lua` (opt-in via `tools/hypr/apply-polish.sh`, `--check`/`--revert`): graphite gradient border with a looping `borderangle`, named beziers plus a spring, per-leaf animations, `no_anim` layer rule for `mono-slate-*`, and binds only on free combos. Syntax was taken from the Hyprland 0.57.2 source; `tools/hypr/validate-lua.py` runs the module against a stub `hl` that enforces those rules (colour format, speed range, styles per leaf, curve kinds).
- Clipboard: `services/Clipboard.qml` over `cliphist`. Launcher clipboard mode with image thumbnails (decoded once into the cache, pruned after 7 days), copy and delete. `bin/mono-slate-clipboard` falls back to the old wofi picker. `tools/hypr/clipboard-keybind.sh` rebinds Super + V.
- Recording: `services/Recording.qml` watches the PID file the existing Caps Lock recording script writes and confirms the process is really wf-recorder. Bar chip with a pulsing dot and elapsed time; click stops via the same script.
- Caps Lock: `services/Keyboard.qml` reads the keyboard LEDs in sysfs (400 ms; sysfs can't be watched). CAPS chip and an OSD card.
- Calendar events: `services/holidays.js` (Croatian public holidays and observances, Easter by the Meeus algorithm), `services/ical.js` (VEVENT and RRULE reader), `services/Events.qml` (reads the vdirsyncer/khal folder when the dashboard opens). The calendar card has per-kind dots, day selection, an agenda and a "next" line. The parser was tested under node with weekly BYDAY+UNTIL, EXDATE, a moved instance, yearly birthdays, `BYDAY=-1FR;COUNT`, multi-day spans and VALARM nesting.
- `check.sh` 34/34.


## 2026-12-01: Avatar, calendar, desktop clock

- `services/User.qml`: login, display name (GECOS from `/etc/passwd`), time-of-day greeting. Avatar from `~/.face`, probed for existence first: the check caught that a missing `~/.face` makes the image loader warn on every dashboard open. Re-probed whenever the dashboard opens.
- Overview user row: square avatar (or a Doto initial over a faint dot grid), greeting, name, distro.
- `CalendarCard`: 6×7 month grid (trailing all-next-month week dropped), today as a solid square, weekends in secondary text, other months disabled. ←/→ browse, the title returns to today (↺ marks a browsed month). The week start is configurable (Monday default).
- `panels/desktop/DesktopClock.qml`: optional Doto clock and date (plus temperature when weather is on) on the Bottom layer, one per screen, with an empty input mask so it's click-through. Five positions, size, margin. Off by default.
- Settings: "Desktop clock" category; week start under Dashboard. The check now also renders the desktop, media and weather settings pages.
- Preview mock fix: a missing file now reports `loadFailed`, like the real FileView, instead of loading as empty.
- `check.sh` 33/33.


## 2026-12-01: Polish pass: icons and motion

**Icons**
- `core/Icons.qml`: one Material Design (outline) set from Symbols Nerd Font Mono, replacing mixed Font Awesome solids.
- Every codepoint was checked against Nerd Fonts' `glyphnames.json` and the font's cmap. They're above U+FFFF, so they're built with `String.fromCodePoint`.
- Level-aware helpers: `volume()`, `wifi()` (4 strength steps), `weather()`, plus a bell-badge state for unread notifications.

**Motion**
- `components/Stagger.qml`: staggered entrance for any existing Column/Row/Grid. A single timeline sets each child's opacity and a Translate shift, so layouts are untouched. Respects reduced motion.
- Motion tokens: `stagger` (28 ms) and `pressScale` (0.96).
- Launcher:
  - Opens with depth: scale from 0.94 at its top edge, a 20 px rise, opacity leading.
  - Rows cascade in on open (not on every keystroke).
  - The accent dot pulses on each keystroke.
- Dashboard and notification center:
  - Drop-reveal from the bar (the clipped panel grows from 55 % height while fading).
  - Cards cascade in on open and on each section change.
  - Sections slide in the direction of travel.
- Session: depth entrance and a tile cascade. Settings: depth entrance and a row cascade on open and on category change.
- Notification popups: a hairline countdown that drains over the timeout, holds while hovered, and restarts on replacement.
- OSD: scale pop, and the level bar glides between values.
- Chips and toggles: press feedback (scale while held). Bar: the window title crossfades on focus change.

`check.sh` 30/30. The motion itself can only be judged live.


## 2026-12-01: Soak test (live, 60 min, active use)

| Metric | Value |
|---|---|
| RSS | start 225.1 MiB, end 227.2 MiB, peak 239.8 MiB |
| RSS growth | +2.10 MiB/hour (~1 % of baseline, cache warm-up level) |
| CPU | avg 5.03 %, peak 9.39 % of one core (~0.4 % of the 12-thread CPU) |

- No leak signature: the peak was reclaimed (240 → 227 MiB) rather than ratcheting up.
- CPU was measured during active use (music with cava at 30 fps, spectrum, Dot, dashboard).

Idle baseline (10 min, nothing open or playing): RSS 198.4 MiB flat (+0.42 MiB/h, peak 198.9), CPU avg 0.44 %, peak 0.60 % of one core. This meets the < 1 % target. The narrow average/peak gap means there are no polling bursts; what remains is the bar's 1 s telemetry and the clock. Active-use RSS sits about 30 MiB above idle and is released afterwards.
- `retire-legacy.sh` ran live: 37 items archived, as in the test on the audit copy.


## 2026-11-30: Legacy cleanup and docs

- Audit of what's still used: Waybar, SwayNC, wlogout and Wofi remain as live fallbacks (login safety net, `use-*`, Super+E/M/V), so they're kept. The caffeine script also lives under `~/.config/waybar/`.
- `tools/retire-legacy.sh`: moves (never deletes) dead files into a timestamped archive, with `--restore`. Covers SwayOSD's config and `start-osd` (only once autostart no longer runs it), editor `*.~N~` backups in desktop config folders, and pre-MONO SLATE backups. MONO SLATE's own rollback backups are excluded.
- Test on the audit's home tree: 37 items. It caught a nested-path bug (a whole folder was moved, then its contents were attempted), now fixed by dropping entries under a listed directory. Clean run, idempotent, restore byte-identical.
- `docs/ROLLBACK.md`: one page covering every reversible change, the revert order, what stays installed and why, and the optional SwayOSD unmerge.


## 2026-11-30: Lock screen: Dot and the dot-matrix info row

- Live: the earlier "still old theme" report was because `apply-hyprlock.sh` hadn't been run yet; it applied cleanly afterwards.
- `bin/mono-slate-lockinfo`: one-line readout (uptime, RAM, CPU temperature from hwmon, load, and unread notifications via the new IPC `notifications unread`, with a 1 s timeout). hyprlock shows it in Doto, updating every 5 s.
- `dotfiles/hypr/dot-sleep.png`: Dot asleep above the clock (same frame as `Mascot.qml`, muted greys, dot-matrix Z). `tools/gen-dot-sleep.py` generates it.
- `apply-hyprlock.sh` now also fills in `@REPO@`, for the image path.


## 2026-11-30: Blur coverage

- Live: compositor blur works behind shell panels (ext-background-effect-v1 is supported by Hyprland 0.57 here), but the launcher had never requested it. The launcher card, notification popups and OSD now request blur limited to the card, not the full-screen surface.
- Blur regions now carry the panel's corner radius (dashboard, notification center, settings, launcher, OSD), so blur doesn't bleed past rounded corners.


## 2026-11-30: Phase 7 (polish), first pass

- Lock screen: `dotfiles/hypr/hyprlock.conf`.
  - Token colours, charcoal fallback background, field `#171717`/`#333333`, amber caps-lock.
  - No hardcoded monitor (`monitor =` everywhere).
  - Now-playing label (`playerctl`, only while playing).
  - `@HOME@` placeholder rendered by `tools/apply-hyprlock.sh`, so no personal path is committed and there's no dependence on hyprlock expanding `$HOME`/`~`. Tested on the audit's file: idempotent, byte-identical revert.
- Reduced motion: Dot now holds still (keeps its face, no bounce/steps/blinks/particles) when animations are off or reduced motion is on.
- Maintainability: `focusedScreen()` was duplicated in 7 overlay windows. It now lives in `ShellState`, and the now-unused `Quickshell.Hyprland` imports are dropped.
- `tools/soak.sh`: samples RSS, CPU and threads of the running instance into CSV, with a summary (growth per hour, average/peak CPU). Verified against a stand-in process.
- `check.sh` 30/30.


## 2026-11-30: Phase 6 live result

- Login migration works: `autostart.log` shows the shell started; no Waybar or SwayNC running.
- Correction: the `QT_LOGGING_RULES` Env pragma had no effect, because Quickshell initialises its log filter before applying pragmas. The rules now go through `qs --log-rules` in `mono-slate-shell start`, and the pragma is removed. Also filtered: `qt.qpa.services` (portal app-ID re-registration, harmless at login).


## 2026-11-30: Phase 6: login migration

- `mono-slate-shell autostart`: starts the shell. On failure (no `qs`, or it doesn't come up) it starts Waybar and SwayNC and sends a critical notification. If `settings.json` has `notifications.server` false, it also starts SwayNC. Logged to `autostart.log`. Tested with stubs: qs missing, start failure, notifications on the shell, notifications on SwayNC.
- `tools/hypr/phase6-autostart.sh`: awk rewrite of the exact Waybar, SwayNC and start-osd exec lines. Originals are kept as `-- (mono-slate phase 6)` comments; existing comments are never touched. It warns if the Phase 4 keybinds or install links are missing. Tested on the audit's `autostart.lua`: 3 lines commented, 1 added, idempotent, byte-identical revert.


## 2026-11-30: Live result: visualiser, Dot, weather

- All working live (Dot moods, spectrum, weather card).
- Log hygiene: `QT_LOGGING_RULES` (shell.qml env pragma) disables only `qt.qpa.wayland.textinput` and `qt.svg` warnings. The first is Qt focus bookkeeping between layer surfaces, the second comes from malformed SVGs in the system icon theme. Nothing from MONO SLATE is filtered.


## 2026-11-30: Visualiser, Dot, weather

- `services/Visualiser.qml`:
  - cava with raw ASCII output. Options verified against cava's `config.c`: `method=raw`, `data_format=ascii`, `ascii_max_range`, delimiters 59/10, `channels=mono`.
  - The config is written to Quickshell's cache dir. The input method is left to cava's default, so it uses what already works with your cava.
  - Runs only while playing and visible (dashboard open, or the bar strip enabled). Bars decay when stopped.
  - Beat detection: low-band energy against its running average, with a 180 ms refractory period.
- `components/VisualiserBars.qml`: dot-matrix spectrum on one Canvas.
- `components/Mascot.qml`, "Dot": original 11×9 dot character, explicitly not Caelestia's bongo cat or any existing character.
  - Moods: sleep (no player), idle (paused: breathing, random blinks), dance (playing: steps, arms, bounce, antenna flash and notes on each beat; steady fallback tempo without cava).
  - One Canvas, repainted only on frame change.
- MediaCard: compact cards show Dot beside the track and the spectrum below; the full card shows spectrum and Dot. When nothing plays, the overview card shows Dot asleep.
- `services/Weather.qml` (approved): Open-Meteo forecast and geocoding over QML `XMLHttpRequest`. No requests until enabled and a place is set. Coordinates rounded to 2 decimals. WMO codes mapped to labels and Font Awesome glyphs.
- Overview weather card: Doto temperature, condition, feels-like and humidity, 3-day mini forecast.
- Settings: new Media and Weather categories.
- Preview mocks gained `SplitParser`, `FileView.blockWrites`/`setText`, and `Quickshell.cachePath`; they had silently lacked APIs the real modules have.
- Weather is not rendered with data in previews, to avoid network calls from the build container.
- `check.sh` 30/30 (new: `mascot`).


## 2026-11-30: Terminal theme and Caelestia gap review

- Ghostty theme `mono-slate` (shell tokens). The previous all-grey ANSI palette is replaced with muted success/warning/error hues, since greyscale made diffs and compiler output ambiguous. Space Mono is kept as the terminal font.
- Starship: two-line prompt in token greys. Git status shows counts in muted grey. The Gentoo mark (U+F30D, as before) turns red on failure. Validated as TOML; the binary couldn't be run here (downloading it was blocked).
- `tools/apply-terminal-theme.sh`: tested on the audit's real `config.ghostty` and `starship.toml`. It comments out 22 colour lines and nothing else, is idempotent, and `--revert` restores both byte-identically.
- `docs/FEATURE-GAPS.md`: Caelestia's modules checked from source. Ten candidate additions, with MONO SLATE-native designs and costs; one (weather) needs approval for third-party network calls.


## 2026-11-30: Incident: bar gone after updating to the settings release

Sequence, from the instance log:
1. `git pull` rewrote files while the shell ran. Quickshell's file watcher reloaded mid-pull, when `shell.qml` already imported `qs.panels.settings` but that directory wasn't there yet. Result: `module "qs.panels.settings" is not installed` and a failed reload (the old generation stayed up).
2. `mono-slate-shell restart` asked the instance to exit. It took longer than the script's 3 s wait, so the script gave up ("shell did not exit") without starting a new instance.
3. The old instance then exited ("Exiting due to IPC request"), leaving no bar and no notification daemon.

Fixes (`9fdd6c4`):
- `settings.watchFiles: false`: updates only apply on an explicit restart, never mid-pull.
- `stop` puts a timeout on `qs kill`, then SIGKILLs the user's own instance pids. `restart` therefore always ends with a running shell.
- Every IPC call in the keybind wrappers has a timeout.

Not a code fault in the settings release: a fresh start loads it cleanly.


## 2026-11-30: Phase 5 (second slice): settings

- `panels/settings/`:
  - Centered panel with a sidebar of ten categories.
  - `SettingRow` provides the controls: switch, range (snapped and scaled to real units), choice, text (commit on Enter or focus-out, Esc reverts) and custom.
  - Only implemented options are exposed: no bar position, no theme presets.
- Accent: six presets plus a validated `#RRGGBB` field.
- Fonts: validated against `Qt.fontFamilies()`; a missing family is flagged rather than rejected.
- Notifications page shows the daemon state and the exact switch command. It doesn't flip the D-Bus owner from a toggle, because that needs SwayNC stopped or a shell restart.
- Config writes are debounced (400 ms), so slider drags don't rewrite `settings.json` on every frame.
- Entry points: gear in the dashboard header; IPC `settings toggle|show <category>`.
- Scope fixes found before running: inline components can't see file ids (category moved to `ShellState`, font check to `Theme`), and a self-referential `description` binding in `FontRow`.
- Previews: one render per category. `check.sh` 26/26.
  - Caught: the mock lacked `Quickshell.shellDir`.
  - Caught: "60 samples" didn't fit; the unit moved into the label.


## 2026-11-30: Phase 5 (first slice): session menu

- `services/Session.qml`: actions with exactly the previous wlogout commands: `hyprlock` (guarded against a second instance), `hl.dsp.exit()` via `Hyprland.dispatch` in Lua mode, and `loginctl suspend|reboot|poweroff`. Nothing privileged; elogind and polkit decide.
- `panels/session/`:
  - Full-screen overlay with a dark scrim (blurred when supported).
  - Doto clock, host and uptime in the header (`SystemInfo` now also refreshes while the session menu is open).
  - Five tiles; the wlogout letters (L E U R S, C) are kept.
  - Log out, restart and shut down arm on the first press and run on the second (3 s window); the tile turns accent and the hint says what will happen.
  - Hover selects, ←/→ move, Enter runs, Esc or a click outside cancels.
  - The overlay starts closing before the action runs.
- IPC target `session` (`toggle|open|close`).
- `bin/mono-slate-session`: toggles the menu; falls back to the old wlogout script when the shell isn't running.
- `tools/hypr/phase5-keybinds.sh`: opt-in, rewrites only the Super+M exec target. Verified against the audit's keybinds.lua (one line changes, idempotent, revert restores).
- `check.sh` 16/16, including session normal and armed renders.


## 2026-11-30: Phase 4 live result #2

- The delayed-destroy fix was insufficient: a destroyed QObject nulls every `var` pointing at it without a change signal, so any card that outlived its entry still read null.
- Final fix (`68449f0`): entries are never destroyed explicitly. They are created parentless (JavaScript ownership) and held in a `var` array, which the GC traces (`list<QtObject>` is not traced). An entry is freed only when no history or card references it.
- Live log after the notification, DND, OSD and keybind tests: clean (only `qt.svg` warnings from the system icon theme).
- Phase 4 complete.


## 2026-11-30: Phase 4 live result #1

- Working live: keybind migration (9 lines, idempotent), `use-notifications` (SwayNC stopped, shell took the name), and action invocation (`notify-send -A` printed the chosen action).
- Bug: `NotificationCard … Cannot read property … of null`. Entries were destroyed immediately on removal while popup delegates were still running their remove transition (and the views hadn't processed the model change yet). Fix:
  - Entries are released with a delayed `destroy()` (after the dismiss animation plus 1 s).
  - Cards read through a null-safe placeholder.
- The offscreen preview could not reproduce the failure on the old code, because its popup column has no remove transition. The fix is reasoned from the live log. A dismiss-while-visible step was added to the preview anyway.


## 2026-11-30: Phase 4: notifications and OSD

**Notifications** (`services/Notifications.qml`, `NotificationEntry.qml`, `panels/notifications/`)
- Quickshell `NotificationServer` behind a `LazyLoader` keyed on `notifications.server`, so SwayNC keeps the D-Bus name until the switch. Every notification is `tracked` (otherwise Quickshell drops it).
- Source findings that shaped the design:
  - The server is a process-wide singleton that keeps `org.freedesktop.Notifications` until the shell exits, so switching back needs a shell restart (`use-swaync` does it).
  - It auto-registers when the current owner quits (`use-notifications` enables, then stops SwayNC).
  - It doesn't expose whether registration succeeded, so "owner" is inferred as enabled and no SwayNC running (pgrep at startup +4 s, on center open, and after switching).
  - `replaces_id` updates the existing object in place without a new signal. Entries bind to the live object, move to the top and re-pop on summary/body change, and freeze a snapshot on close.
- History: newest first, capped (default 50; oldest non-critical evicted and dismissed). Grouped by app in the center. Withdrawn (`CloseRequested`) notifications leave history. `transient` ones are dropped when their popup hides.
- Popups: one shared expiry ticker. Timeout is the sender's value, else the configured default; `0` means never; critical never expires. Hover holds. Max 4. Slide in, collapse out. Hidden while the center is open.
- DND (persisted): no popups except critical; everything still goes to history.
- Actions: buttons for non-default actions; body click runs the default action. `resident` notifications survive invocation.
- Bar bell: unread count (accent only if something critical is present), DND glyph, right-click toggles DND.
- `bin/mono-slate-notify`: routes Super+N / Super+Shift+N to whichever daemon owns notifications.

**OSD** (`panels/osd/`)
- Volume, mic mute and track change. Driven by PipeWire/MPRIS state with a 1.5 s startup arm. Suppressed while any shell overlay is open. Empty input mask, so it never takes clicks.
- `bin/mono-slate-media`: `wpctl` (volume capped at 100 %) and `playerctl`. Replaces the `swayosd-client` binds, which were broken because swayosd isn't installed.
- `tools/hypr/phase4-keybinds.sh`: opt-in rewrite of the 9 exec targets with a backup, `--check` and `--revert`. Verified against the audit's keybinds.lua (idempotent, revert restores).

**Verified here**: `check.sh` 14/14, including notifications and OSD renders.
- Caught: a bare `for` statement as a handler (syntax error).
- Mock-only findings: `transient` is a reserved QML identifier (fine on the C++ object via JS member access), and the IconImage mock lacked `status`.

**Needs a live check**: `use-notifications` / `use-swaync` round trip; `notify-send` with actions (`notify-send -A yes=Yes -A no=No hi`); critical (`-u critical`); replacement; DND; OSD from the keys after the keybind migration.


## 2026-11-30: Phase 3 live result #2

- Night light, Power and Display all work live.
- Fixed: power-profiles detection also counted *activatable* D-Bus names. The PPD service file is installed, but on OpenRC D-Bus can't start it, so Quickshell's activation attempt failed and logged warnings. Detection now requires the name to be running.
- Fixed: `linkSpeed of null` in NetworkSection during reconnects (`wired` briefly lagged `primary`). Guarded on the device itself.
- Phase 3 complete.


## 2026-11-30: Phase 3 (second slice): Power and Display

**Power** (`services/Power.qml`, `PowerSection`)
- Caffeine (existing script) and Lock now (`loginctl lock-session`, which hypridle routes to hyprlock).
- Idle timeline parsed from `~/.config/hypr/hypridle.conf` listeners (watched for edits). Shows whether hypridle is running and whether caffeine is pausing it.
- Power profile: only when `org.freedesktop.UPower.PowerProfiles` is on the system bus (power-profiles-daemon or tuned-ppd), checked with `dbus-send`. `PowerProfileCard.qml` is loaded via `Loader` only in that case, so a missing daemon never touches Quickshell.Services.UPower or logs warnings. Not expected on this system (neither daemon runs under OpenRC here).
- CPU policy, read-only: scaling driver, governor and EPP from cpufreq sysfs; sched_ext state and scheduler from `/sys/kernel/sched_ext` (scx_loader runs here).

**Display** (`services/Display.qml`, `DisplaySection`)
- Night light: hyprsunset CLI (`-t`) and IPC (`hyprctl hyprsunset temperature N` / `identity`) verified against hyprsunset source (v0.4.0). The shell owns a `hyprsunset -t N` process while enabled, so stopping it restores gamma. Temperature changes go over IPC, debounced 120 ms. An externally started hyprsunset is driven over IPC and never killed. State persists in `settings.json` (`display.nightLight`, `display.nightLightTemperature`).
- Monitor info from Hyprland IPC (`lastIpcObject`): mode, scale, position, VRR, pixel format, HDR/BT.2020/VRR capability, physical size and diagonal. Refreshed when the section opens.
- Brightness: not offered. It needs ddcutil (DDC/CI) on this HDMI monitor, which is not installed. Stated in the UI.

**Overview**: quick toggles are now a 2×2 grid adding Night light.

**Verified here**: `check.sh` (12 renders plus the name-clash check) passes. `Display` and `Power` don't collide with any framework type.

**Needs a live check**: night light on/off and temperature drag; the logged power-profiles detection result (`[mono-slate] power profiles daemon: …`); the Power section showing your real driver, EPP and scx scheduler; the Display section's VRR and HDR flags.


## 2026-11-30: Phase 3 live result #1

- Sensor discovery on the real machine found all 11 keys: `nvmeTemp, cpuTemp, gpu_edge, gpu_junction, gpu_mem, gpuPower, gpuPowerCap, gpuFan, gpuFanMax, gpuSclk, gpuMclk`.
- Bug: the Network section rows were empty (`Unable to assign [undefined]`). The `Network` service shared its name with Quickshell.Networking's compiled `Network` type, which wins at runtime. Renamed it to `NetworkStatus`.
- Prevention: `tools/preview/reserved-names.txt` lists every type exported by Quickshell v0.3.2 (generated from source) and by QtQuick/QtQml. `check.sh` now fails if any shell file name reuses one. It flags both historical clashes (`State`, `Network`).
- The offscreen mocks couldn't reproduce this clash: a composite mock type doesn't override a shell type the way a compiled type does. That's why a static check was needed.
- `qt.qpa.wayland.textinput` warnings are QtWayland text-input-v3 bookkeeping when focus moves between surfaces. They're harmless and not from shell code.


## 2026-11-30: Phase 3 (first slice): unified dashboard

**Services (new)**
- `Sensors`:
  - hwmon discovery by driver name and sysfs label: k10temp/zenpower/coretemp for the CPU; amdgpu edge/junction/mem, power, cap, fan, sclk and mclk; NVMe.
  - CPU frequency from `/proc/cpuinfo`.
  - Reads through an `Instantiator` of FileViews, only while the panel is open. Static keys are read once.
- `NetStats`: `/proc/net/dev` rate for the primary interface. 1 s while open, idle interval otherwise. Resets on interface change or counter wrap.
- `Storage`: `df` every 10 s while open. btrfs subvolumes are collapsed per device.
- `SystemInfo`: uptime, load, kernel, distro, hostname, zram0 (`mm_stat`, `comp_algorithm`).
- `Media`: MPRIS. The chosen player wins, then any playing one, then the first. `positionChanged()` ticks only while playing and the panel is open, as the API docs recommend.
- `Audio`: sink/source lists (streams excluded), default device selection via `preferredDefaultAudioSink/Source`, input volume.
- `SystemStats`: per-core usage, and history buffers for CPU/RAM/GPU.

**UI**
- Components: Graph (Canvas line/area or dot-matrix columns), Slider, Toggle, Card, KeyValue, UsageBar.
- `panels/dashboard`:
  - Top-layer surface below the bar. It respects the bar's exclusive zone, so the bar stays clickable while the panel is open.
  - Transparent click-outside catcher; exclusive keyboard focus while open.
  - Height eases between sections; sections crossfade.
- Bar entry points: the clock opens Overview, network opens Network, volume opens Audio (pavucontrol moved to middle-click).
- IPC target `dashboard` (`toggle`, `show <section>`, `close`).

**Verified here**
- `tools/preview/check.sh`: lint plus 10 offscreen renders, failing on any QML warning. All pass.
- Bugs it caught:
  - Missing `qs.services` import in StatTile.
  - Inline components referencing ids of the enclosing file (not in scope).
  - Panel height one margin short, so every section was clipped.
  - Network rates overlapping the graph.
  - The committed `state_check.qml` had been left in its "old code" form by an earlier experiment.

**Needs a live check**
- Real sensor discovery output (logged as `[mono-slate] sensors: …`).
- Device switching persisting through WirePlumber.
- MPRIS with a real player and album art.
- The keyboard focus path when opening from a bar click.
- Idle cost with the panel closed (expected: unchanged from Phase 2).

**Next slice:** Power (caffeine and sleep behaviour, power profiles if available) and Display (hyprsunset night light, mode and refresh info).


## 2026-11-30: Phase 2 live result

- First live run: the launcher button failed with `TypeError: Property 'toggleOverlay' of object QtQuick/State is not a function`. QtQuick's own `State` type shadowed the `State` singleton in files importing QtQuick. Renamed it to `ShellState` and added `tools/preview/state_check.qml` (it fails on the old code, passes on the new).
- After the fix: launcher opens via IPC and Super+E (keybind change applied with backup). The log is clean apart from `qt.svg` warnings from malformed SVGs in the system icon theme, not from MONO SLATE.
- Phase 2 marked complete.


## 2026-11-30: Phase 1 live test, Phase 2 launcher

**Phase 1 live result** (Gentoo, Quickshell 0.3.2)
- Starts cleanly. Diagnostics confirmed: GPU discovered at `card0`, audio `ALC897 Analog`, network `Ethernet`, caffeine script reachable.
- Fixed three first-run log warnings:
  - Tray icons are now loaded synchronously. Quickshell's icon provider is a main-thread pixmap provider, so async loading from Qt's loader thread was a crash risk.
  - The first telemetry read was cancelled by an immediate timer reload.
  - Config was reported as `defaults` after creating the file.
- Rejected `preload: false` for the telemetry files: in 0.3.2 it makes `reload()` skip the async read, so samples would have stopped updating.

**Phase 2: launcher**
- `services/Apps.qml`:
  - Indexes `DesktopEntries` (live updates), hiding `NoDisplay`.
  - Fuzzy ranking via `fuzzy.js`: name gets full fuzzy matching; generic name, keywords, id and comment get word-start matches only.
  - Frecency boost, persisted to `~/.local/state/mono-slate/launcher.json` and capped at 200 entries.
  - `Terminal=true` apps go through `launcher.terminal`, because `DesktopEntry.execute()` ignores that key.
- `services/calc.js`: eval-free recursive-descent calculator with conventional precedence (`-3^2 = -9`, `2^3^2 = 512`).
- `panels/launcher/`:
  - Full-screen overlay layer on the focused monitor; the scrim click closes it.
  - Exclusive keyboard focus only while open.
  - Fixed-height card, so it never resizes while typing.
  - Animated with the enter and exit curves.
- IPC: `qs -c mono-slate ipc call launcher toggle|open|close`.
- `bin/mono-slate-launcher`: toggles the launcher, falling back to `wofi --show drun` when the shell isn't running (verified with stub `qs` and `wofi`).
- The bar button now toggles the native launcher.

**Verified here:**
- Fuzzy and calc unit checks in node.
- Offscreen renders of empty, search, calc, command and no-match states. These caught:
  - Over-broad matching (`te` hit every app through mid-word description matches).
  - The highlight inset being ignored, because ListView owns the highlight geometry.
  - An illegible Doto `=` glyph.
  - A wrong footer action label.

**Needs a live check:**
- Keyboard focus on open, Esc and click-outside.
- Real icon theme lookups.
- Whether Hyprland's default layer animation stacks on top of the launcher's own animation (a `layersIn`/`layersOut` tweak for namespace `mono-slate-launcher` may be needed).
- Clipboard copy from a calc row.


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
