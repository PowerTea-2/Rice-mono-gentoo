# MONO SLATE

*Technology, without the noise.*

A Quickshell desktop shell for Gentoo + Hyprland: layered charcoal surfaces, dot-matrix
details, restrained red accent.

**Version 1.3.2** ([changelog](CHANGELOG.md)). Bar with a dynamic island, launcher with clipboard history, unified
dashboard with calendar, notifications, OSD, session menu, settings, lock screen theme, terminal
theme and an opt-in Hyprland polish module. The shell starts at login with an automatic fallback. Full undo: [`docs/ROLLBACK.md`](docs/ROLLBACK.md). Waybar, Wofi, SwayNC, SwayOSD and Wlogout
remain in place. See [`docs/PHASE0.md`](docs/PHASE0.md) for the audit, plan and roadmap, and
[`docs/DEVLOG.md`](docs/DEVLOG.md) for what was built and tested.

![Top bar preview](docs/preview-bar.png)

![Launcher preview](docs/preview-launcher.png)

![Dashboard preview](docs/preview-dashboard.png)

*Previews are rendered offscreen against mock Quickshell modules (`tools/preview`); they are not live screenshots.*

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

`install.sh` only creates symlinks and backs up anything already at those paths:

| Link | Target |
|---|---|
| `~/.config/quickshell/mono-slate` | `quickshell/mono-slate/` |
| `~/.local/bin/mono-slate-shell` | `bin/mono-slate-shell` |
| `~/.local/bin/mono-slate-launcher` | `bin/mono-slate-launcher` |
| `~/.local/bin/mono-slate-clipboard` | `bin/mono-slate-clipboard` |
| `~/.local/bin/mono-slate-notify`, `-media`, `-session`, `-lockinfo` | `bin/…` (keybind and hyprlock helpers) |
| `~/.icons/MonoSlate` | `dotfiles/icons/MonoSlate/` (cursor theme) |

`~/.local/bin` isn't on PATH by default; call the scripts by full path or add it to your shell
profile. `install.sh` does not edit Hyprland config, stop Waybar or install packages.

## Try it

```bash
~/.local/bin/mono-slate-shell use-quickshell
```

This starts MONO SLATE and stops Waybar.

## Start at login (Phase 6)

```bash
~/src/rice-mono-gentoo/tools/hypr/phase6-autostart.sh --check
```

```bash
~/src/rice-mono-gentoo/tools/hypr/phase6-autostart.sh
```

In `autostart.lua` this replaces the Waybar line with `mono-slate-shell autostart` and comments out
the SwayNC and SwayOSD lines; the originals stay in the file as comments. `autostart` starts the
shell. If the shell can't start (Quickshell missing or broken), it starts Waybar + SwayNC instead
and sends a critical notification, so a login never ends up without a bar. SwayNC is also started
when you've handed notifications back to it. Log: `~/.local/state/mono-slate/autostart.log`.

Undo with `--revert`; Waybar and SwayNC start again from the next login.

## Lock screen (hyprlock)

`dotfiles/hypr/hyprlock.conf` is your existing Nothing-style lock screen, brought onto the shell's
tokens:
- Charcoal fallback background, `#171717` field with a `#333333` outline.
- Amber caps-lock warning; red stays for the user name and failures.
- All monitors instead of a hardcoded `HDMI-A-1`.
- A "now playing" line that only appears while music plays.

Wallpaper, Doto clock and layout are unchanged.

```bash
~/src/rice-mono-gentoo/tools/apply-hyprlock.sh --check
```

```bash
~/src/rice-mono-gentoo/tools/apply-hyprlock.sh
```

Then test with `hyprlock` and unlock with your password. `--revert` restores your original.

## Soak test

```bash
~/src/rice-mono-gentoo/tools/soak.sh 60 10
```

This samples the shell's memory and CPU every 10 s for an hour, writing a CSV to
`~/.local/state/mono-slate/`, then prints RSS start/end/peak, growth per hour and average/peak CPU.

## Retire legacy files

```bash
~/src/rice-mono-gentoo/tools/retire-legacy.sh --check
```

```bash
~/src/rice-mono-gentoo/tools/retire-legacy.sh
```

Moves files that nothing uses anymore into `~/.local/state/mono-slate/retired/<timestamp>/`
(SwayOSD's config and start script, editor `*.~N~` backups, pre-MONO SLATE backups), with
`--restore` to put them back. Nothing is deleted. Waybar, SwayNC, wlogout and Wofi stay, because
they're the fallbacks; see `docs/ROLLBACK.md`.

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

## Plasma 6 (in progress)

MONO SLATE as a theme for the stock Plasma desktop, for a floating-window session next to
Hyprland. Plan and status: [docs/PLASMA-PLAN.md](docs/PLASMA-PLAN.md). Phases 1–4 (colour scheme,
fonts, Konsole, Kvantum widget style, Klassy window frames, Plasma Style) are ready:

```bash
~/src/rice-mono-gentoo/plasma/install.sh --check
```

```bash
~/src/rice-mono-gentoo/plasma/install.sh
```

`--revert` restores the backup. `~/.config/kdeglobals` is shared with Qt apps in the Hyprland
session, so they get the same colours.

Phase 5 adds the top bar (launcher, desktop dots, window title, Doto clock, CPU/RAM/GPU meters,
tray) and turns the bottom panel into a floating dock. Run it inside the Plasma session:

```bash
~/src/rice-mono-gentoo/plasma/panel.sh --check
```

```bash
~/src/rice-mono-gentoo/plasma/panel.sh
```

`plasma/panel.sh --revert` puts the panels back as they were.

Phase 6 makes Meta open KRunner, centred like the MONO SLATE launcher (the Application Launcher
keeps Alt+F1 and the bar button), and installs the MONO SLATE Alt+Tab switcher:

```bash
~/src/rice-mono-gentoo/plasma/menus.sh --check
```

```bash
~/src/rice-mono-gentoo/plasma/menus.sh
```

`plasma/menus.sh --revert` puts the shortcuts and switcher back.

Phase 7 installs the MONO SLATE global theme: the splash screen (Dot waking up over the
wordmark), the logout screen (the session menu with its L E U H R S keys), and
`~/Pictures/nothing-dots.png` on the lock screen. Panels stay as they are:

```bash
~/src/rice-mono-gentoo/plasma/theme.sh --check
```

```bash
~/src/rice-mono-gentoo/plasma/theme.sh
```

`plasma/theme.sh --revert` undoes it. The login screen (SDDM) gets the hyprlock design. It is
installed system-wide, so it needs root:

```bash
~/src/rice-mono-gentoo/plasma/sddm.sh --check
```

```bash
sudo ~/src/rice-mono-gentoo/plasma/sddm.sh
```

`sudo plasma/sddm.sh --revert` undoes it. The volume and brightness popups get the OSD card's
segmented meter from the Plasma Style: run `plasma/install.sh` again.

## Terminal (Ghostty + Starship)

`dotfiles/ghostty/themes/mono-slate` uses the shell's colour tokens: charcoal `#101010`
background, red cursor, and an ANSI palette of muted success/warning/error tones so diffs and build
logs stay readable. `dotfiles/starship/starship.toml` is a two-line prompt in the same greys, with
the Gentoo mark turning red after a failed command.

```bash
~/src/rice-mono-gentoo/tools/apply-terminal-theme.sh --check
```

```bash
~/src/rice-mono-gentoo/tools/apply-terminal-theme.sh
```

This links the theme, comments out only the colour keys in `config.ghostty` (font, padding and
notification settings stay), adds `theme = mono-slate`, and links the Starship config. Backups are
made first. `--revert` restores both files exactly.

## Cursors

`MonoSlate` is an XCursor theme in the same style: white arrow with a black outline, red for
links, no-go and the crosshair centre, a dot ring for busy. 26 shapes, 70 CSS and X11 names,
sizes 24 to 96 (HiDPI scales pick the matching size). Anything missing falls back to Adwaita.
`install.sh` links it to `~/.icons/MonoSlate`; the polish module turns it on when that link exists
(`XCURSOR_THEME`, size 24, hyprcursor off, so Hyprland, GTK and Qt draw the same theme). Without the
link it changes nothing. After installing, apply it without logging out:

```bash
hyprctl setcursor MonoSlate 24
```

Apps already open keep their old cursor until restarted. Rebuild with
`tools/cursors/gen-cursors.py` (PySide6); `tools/cursors/test-cursors.py` checks the files, the
names and that libXcursor loads them.

## Configure

Open **Settings** from the gear in the dashboard header, or:

```bash
qs -c mono-slate ipc call settings toggle
```

Categories: Appearance (accent, opacity, blur, radius, borders), Typography (fonts, validated
against installed families, and text scale), Animation (on/off, reduced motion, speed), Bar,
Launcher, Dashboard, Notifications, OSD & Display, Telemetry, About. Everything applies live and is
saved to `settings.json` (writes are debounced). ↑/↓ switch categories, Tab moves between controls,
Esc closes.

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
| Dot-matrix button | Toggle the launcher |
| Clock | Dashboard: Overview. In the island layout the clock is the [dynamic island](#dynamic-island). |
| Network | Dashboard: Network |
| Workspace dot | Click to focus. Scroll to cycle through existing workspaces. |
| Console glyph | Scratchpad terminal, always shown: click toggles it, or launches it if it isn't open (`bar.scratchpad`, `bar.scratchpadCommand`). Other special workspaces get a glyph while they exist. Bright while shown. |
| Tray icon | Left: activate. Right: menu. Middle: secondary. Scroll: forwarded to the app. |
| Red dot + timer | Shown while recording (Caps Lock script). Click stops it. |
| CAPS | Shown while Caps Lock is on; toggling it also shows an OSD |
| Gamepad | Shown while game mode is on. Click turns it off. |
| Coffee | Caffeine toggle (existing elogind script) |
| Volume | Click: Dashboard (Audio). Middle-click: pavucontrol. Right-click: mute. Scroll: ±5 %. |
| Bell | Notification center (SwayNC until switched). Right-click: Do Not Disturb. Middle-click: hide popups (they stay in the center). Shows the unread count, red while an unread one is critical. |

Keyboard: all existing Hyprland binds are unchanged unless you apply the
Super + E change below.

## Dynamic island

The default layout since 1.3. The clock in the middle of the bar is one shape that morphs into
whatever needs attention, then back. Width, height and corners ride the same spring, and the
contents fade in as the shape arrives.

![Island states: rest, volume, track, player peek; notification drawer](docs/preview-island.png)

**One piece with the bar** (1.3.1). Below the bar, the island is the bar: one fill and one hairline
run from the strip around it, with curved joins where it leaves the strip, like the notification
drawer. The pill's own outline fades as it grows out and comes back as it returns.

![The dashboard grown out of the island, joined to the bar](docs/preview-island-dashboard.png)

| It becomes | When |
|---|---|
| Clock and date | At rest. While recording, a red dot and timer sit on its left (click stops the recording). While a player plays, the album art sits on its right, plus the spectrum if the visualiser is running. |
| Volume or microphone level, Caps Lock | They change, from any source (keys, pavucontrol, scripts). The pointer on it holds it. Another step makes it bounce. |
| Track | The track changes (3.5 s). |
| Player controls | You point at it for a moment while a player is up (Settings → Bar → **Peek on hover**). |
| Launcher, dashboard, session menu | They open. They grow out of the island and shrink back into it. A click outside or Esc closes them. |

Mouse:
- Click at rest opens Dashboard: Overview.
- Click on a level opens Dashboard: Audio.
- Click on a track or on the player controls opens Dashboard: Media.
- Middle-click plays or pauses.

**Room on the bar.** While the island is wider than at rest, the window title shortens to make
room. On a narrow screen, a side of the bar the island reaches fades out until it shrinks back.
Where the island would run into the open notification drawer, it shows as its own card instead.

**Notifications** hang from the bar's right end as part of the bar. Popups stack in a drawer that
grows and shrinks with them, and the bell opens the notification center in the same drawer.

**Workspaces.** The active marker stretches as it travels to the next dot.

**Over a fullscreen window** (not a maximized one) the bar slides away and the shell's surface
unmaps, so games and video keep direct scanout. Levels, track changes and notifications still
show, hanging from the screen's top edge, then the surface unmaps again. When the bar comes back,
the resting pill reappears once the bar is in place.

**Classic layout.** Settings → Bar → **Style** → Classic brings back the 1.2 layout: separate
panel windows and the OSD at the bottom. The switch applies live.

**Layer namespaces:**
- `mono-slate-surface`: one full-screen surface per screen. Clicks pass through everywhere except
  the drawn shapes.
- `mono-slate-bar-zone`: 1 px tall; it reserves the bar's space.

The surface asks for blur only behind its shapes. **Don't add a Hyprland `blur` layer rule for
`mono-slate-surface`**: it would blur the whole screen. The polish module's `no_anim` rule
already covers both namespaces.

## Launcher

| Input | Result |
|---|---|
| Text | Fuzzy search over app names, then generic names, keywords, ids and descriptions (word starts only) |
| `2^10*3`, `sqrt(2)`, `pi*2` | Calculator row. Enter copies the result to the clipboard. |
| `>command` | Runs `sh -c command` |
| `game`, `lock`, `dnd`, `wall`… (2+ letters) | Up to 4 **action** rows after the apps: lock, suspend, log out, restart, shut down, caffeine, night light, game mode, Do Not Disturb, wallpapers, clipboard, dashboard, settings. Log out / restart / shut down open the session menu on that item, so they still need confirming. |
| Anything (2+ characters) | Last row: **search the web** for it, opened with `xdg-open`. A query nothing else matches is one Enter away. Engine: `launcher.webSearch` (Settings → Launcher; default DuckDuckGo, `%s` is the query, empty turns it off). Nothing is sent until you pick the row. |
| `?query` | Only the web search row |
| Empty query | Recently used apps first, then A–Z |

Keys: ↑/↓, Tab/Shift+Tab, Ctrl+N/P, Ctrl+J/K, PgUp/PgDn, Enter, Esc. Click outside to close.
Apps with `Terminal=true` open in `launcher.terminal` (default `ghostty -e`).
Usage history: `~/.local/state/mono-slate/launcher.json`.

### Clipboard history (Super + V)

The launcher in clipboard mode lists `cliphist` history: text, links and images (with
thumbnails). Type to filter, Enter copies the entry back, Shift+Delete removes it.
`qs -c mono-slate ipc call launcher clipboard`. To point Super + V at it (the wofi picker stays
as the fallback when the shell isn't running; backup `keybinds.lua.bak-clipboard`):

```bash
~/src/rice-mono-gentoo/tools/hypr/clipboard-keybind.sh
```

### Wallpapers (Super + B)

A 3-column thumbnail grid of the images in your waypaper folder
(`~/.config/waypaper/config.ini`, or `wallpaper.folder` in settings). Type to filter, arrows move,
Enter or click applies it through `waypaper --wallpaper` (so waypaper restores it at login),
falling back to `awww img`. The launcher stays open so you can try several; Esc closes.
`qs -c mono-slate ipc call launcher wallpapers`.

## Calendar

The Overview calendar marks days with dots: **red** for Croatian public holidays, **white** for
your events, **grey** for observances (Christmas Eve, Mother's Day, St. Nicholas, Halloween, …).
Easter, Easter Monday and Corpus Christi are computed per year. Click a day for its agenda;
an empty day shows the next thing coming up. Toggles and the folder are under
Settings → Dashboard.

Your own events come from a local folder of `.ics` files, one subfolder per calendar, the layout
vdirsyncer syncs and khal edits. The shell only reads it (when the dashboard opens, at most every
30 s). Setup:

```bash
sudo emerge --ask app-misc/khal dev-python/vdirsyncer
```

`~/.config/vdirsyncer/config` (Google, Nextcloud, iCloud, Fastmail … all speak CalDAV;
see the vdirsyncer docs for Google's OAuth variant):

```ini
[general]
status_path = "~/.local/share/vdirsyncer/status/"

[pair calendars]
a = "calendars_local"
b = "calendars_remote"
collections = ["from a", "from b"]
metadata = ["displayname"]

[storage calendars_local]
type = "filesystem"
path = "~/.local/share/calendars/"
fileext = ".ics"

[storage calendars_remote]
type = "caldav"
url = "https://caldav.example.com/"
username = "you"
password.fetch = ["command", "pass", "caldav"]
```

```bash
vdirsyncer discover && vdirsyncer sync
```

Sync periodically, e.g. inside the `hl.on("hyprland.start", function() … end)` block of
`autostart.lua`: `hl.exec_cmd("sh -c 'while :; do vdirsyncer sync; sleep 900; done'")`, or a cron job. No server? khal alone works: point its `[calendars]` at
`~/.local/share/calendars/*` (`type = "discover"`) and add events with
`khal new 2026-12-24 19:00 Dinner`.

Supported: all-day and timed events, multi-day spans, DAILY/WEEKLY/MONTHLY/YEARLY repeats
(INTERVAL, COUNT, UNTIL, BYDAY incl. "last Friday", BYMONTHDAY, BYMONTH), exceptions and moved
instances. Times with a time zone are shown as local wall time.

## Hyprland polish (opt-in)

`dotfiles/hypr/mono_slate/polish.lua` loads last and only overrides looks and adds unused binds:

- Borders: active windows get an animated graphite gradient (white → grey → near-black → back,
  slowly rotating); inactive ones a dark static gradient. 2 px, 6 px rounding.
- Motion: spring window open/move, quick exit curve, sliding workspaces, vertical special
  workspace, fades for everything else. Shell surfaces (`mono-slate-*`) skip Hyprland's layer
  animation since they animate themselves.
- New binds (all were free): Super+Space dashboard, Super+I settings, Super+Shift+WASD move
  window, Super+Ctrl+WASD resize (hold to repeat), Super+LMB drag, Super+RMB resize, Super+J
  toggle split, Super+C center, Super+B wallpapers, Super+G game mode, Super+Ctrl+N hide
  notification popups (shell or SwayNC).
- Cursor: the MonoSlate theme when `~/.icons/MonoSlate` is linked (see [Cursors](#cursors)).

```bash
~/src/rice-mono-gentoo/tools/hypr/apply-polish.sh --check
```

```bash
~/src/rice-mono-gentoo/tools/hypr/apply-polish.sh
```

`--revert` removes it. Check with `hyprctl configerrors`.

## Dashboard

One panel with five sections: **Overview** (quick toggles, CPU/GPU/RAM/VRAM, network,
storage, volume, now playing), **Audio** (levels, mute, output/input device selection),
**Network** (connection, throughput graphs, Wi-Fi list when a Wi-Fi device exists),
**Media** (MPRIS: art, seek, controls, player switcher), **Power** (caffeine, lock, idle
timeline from hypridle.conf, power profile if a profiles daemon exists, CPU driver/governor/EPP,
sched_ext scheduler), **Display** (night light via hyprsunset with colour temperature and an
optional schedule, monitor mode/scale/VRR/HDR info) and **System** (per-core CPU,
temperatures, frequencies, GPU power/fan/clocks, memory/swap/zram, storage, kernel, uptime).

Keys: ←/→ or Ctrl+Tab switch sections, 1–7 jump, Tab moves between controls, ←/→ adjust a
focused slider, Esc closes. Click outside to close.

Sensors are discovered from hwmon at startup and only read while the panel is open. Rows for
sensors your hardware doesn't expose are hidden.

IPC: `qs -c mono-slate ipc call dashboard toggle`, or `… dashboard show <section>`
(`show` closes the panel if that section is already showing).

### Night light schedule

Settings → OSD & Display → **Night light schedule**: on at one time, off at another (24 h,
default 20:00–07:00; may cross midnight). It acts only at those two times, so switching night
light by hand holds until the next one, across restarts too. A switch time missed while the shell
wasn't running (machine off, suspended) is caught up when it starts. The Display card shows the
next switch (`ON · OFF AT 07:00`).

### Game mode

Turns off animations, blur and shadows (and gaps, unless `gameMode.noGaps` is off) through
`hyprctl eval`, and holds notification popups (critical ones still show). Turning it off runs
`hyprctl reload`, which restores your config exactly. It survives config reloads and shell
restarts. Super+G (polish module), the Overview tile, the launcher (`game`), or
`qs -c mono-slate ipc call gamemode toggle`.

### Per-app volume and recordings

Dashboard → Audio lists every app playing sound with its own slider and mute. Dashboard → Media
lists the last recordings from `~/Videos/Recordings` (`recording.folder`): click opens one, the
bin icon moves it to the trash (second click within 3 s confirms).

## Dot, the visualiser and weather

![Dot in each mood](docs/preview-dot.png)

**Dot** is MONO SLATE's dot-matrix mascot, an original 11×9 character with a red antenna tip. It
lives in the dashboard's media cards:

- **Asleep** when no player is open. Eyes shut, z's drift up.
- **Idle** when the player is paused. It breathes and blinks.
- **Dancing** when music plays. It steps, waves, bounces and flashes its antenna on every beat
  detected from the audio, and sends up little notes. Without cava it bobs on a steady tempo.

The **visualiser** is a dot-matrix spectrum from `cava` (installed). cava only runs while something
plays *and* the spectrum is on screen: the dashboard, or the optional bar strip.

**Weather** (Open-Meteo, no account) is off by default. Enable it in Settings → Weather and enter a
city. The city name is looked up once; after that only coordinates rounded to ~1 km are sent, every
30 minutes by default. Celsius or Fahrenheit. A card appears in the Overview with the current
conditions and the next three days.

All of it is in Settings → Media / Weather.

## Notifications

A full freedesktop notification server: popups (top right, in a drawer hanging from the bar in
the island layout, newest first, hover holds them),
action buttons, critical urgency (no timeout, accent bar), history grouped by app, Do Not Disturb
(critical still shows), clear per app or all. Apps that withdraw a notification remove it.

**Timeouts.** A popup stays as long as its app asks, kept between 2 and 60 s; 5 s
(`notifications.timeout`) when the app doesn't say. "Never expire" is honoured only when the
notification has buttons to press (a call, a reminder). With **Use apps' timeouts** off, every
popup uses the 5 s. Popups waiting for a free slot don't count down until they're shown.

**Replacing instead of stacking.** A new notification takes the place of older ones from the same
app that say the same thing, in the popups and in the center:
- the same stack tag (`x-dunst-stack-tag`, `x-canonical-private-synchronous`), as volume and
  brightness scripts send;
- a player's "now playing" notification for the next track (matched against MPRIS);
- identical text, shown once with a count (`×3`).

**Track popups** off keeps now-playing notifications in the center only (the OSD shows track
changes anyway).

**Mouse.** Click runs the notification's default action, or hides the popup if it has none.
Right-click hides it without the action. Middle-click or × dismisses it. Hidden popups stay in
the center. Super+Ctrl+N (polish module), middle-click on the bell or
`qs -c mono-slate ipc call notifications hidePopups` hides every popup;
`~/.local/bin/mono-slate-notify hide` does the same and uses SwayNC (`--hide-all`) when it owns
notifications.

SwayNC keeps handling notifications until you switch. Only one daemon can own them:

```bash
~/.local/bin/mono-slate-shell use-notifications
```

To switch back (restarts the shell, starts SwayNC):

```bash
~/.local/bin/mono-slate-shell use-swaync
```

SwayNC still starts from Hyprland autostart at login until Phase 6. After a login, run
`use-notifications` again (the bar shows "SWAYNC STILL RUNNING" in the center when that's needed).

Center keys: Esc closes, D toggles DND, Delete clears all.

## OSD and media keys

Volume, microphone mute, Caps Lock and track changes show in the island (classic layout: a small
OSD above the bottom edge). It reacts to the actual PipeWire/MPRIS state, so it also appears for
changes made elsewhere. It stays hidden while a shell panel is open.

Your current volume/media keys call `swayosd-client`, which isn't installed, so they do nothing.
`bin/mono-slate-media` replaces them using `wpctl`/`playerctl`; it works with or without the shell.
The notification keys move to `mono-slate-notify`, which uses the shell or SwayNC, whichever owns
notifications. The keys themselves don't change. To apply (with a backup):

```bash
~/src/rice-mono-gentoo/tools/hypr/phase4-keybinds.sh --check
```

```bash
~/src/rice-mono-gentoo/tools/hypr/phase4-keybinds.sh
```

To revert:

```bash
~/src/rice-mono-gentoo/tools/hypr/phase4-keybinds.sh --revert
```

## Session menu

Lock · Log out · Suspend · Restart · Shut down, using the same commands as the previous wlogout
layout (`hyprlock`, Hyprland exit, `loginctl suspend|reboot|poweroff`), with the same letter keys
(L E U R S, C or Esc to cancel). Log out, Restart and Shut down need a second press within 3 s.
←/→ select, Enter runs, click outside cancels.

To move Super + M from wlogout to it (wlogout remains the fallback if the shell isn't running):

```bash
~/src/rice-mono-gentoo/tools/hypr/phase5-keybinds.sh
```

`--check` previews the change and `--revert` restores the backup.

### Super + Space (opt-in)

Super + Space is unused in your config. To bind it (with a backup):

```bash
cp ~/.config/hypr/mono_slate/keybinds.lua ~/.config/hypr/mono_slate/keybinds.lua.bak-dashboard && printf '\n-- MONO SLATE dashboard\nhl.bind("SUPER + SPACE", hl.dsp.exec_cmd("qs -c mono-slate ipc call dashboard toggle"))\n' >> ~/.config/hypr/mono_slate/keybinds.lua
```

### Super + E (opt-in)

This replaces Wofi on Super + E, keeping Wofi as an automatic fallback whenever MONO SLATE
isn't running. It is one line in your Hyprland config, with a backup:

```bash
sed -i.bak-mono-slate 's|^local launcher = "wofi --show drun"$|local launcher = os.getenv("HOME") .. "/.local/bin/mono-slate-launcher"|' ~/.config/hypr/mono_slate/keybinds.lua
```

To revert:

```bash
mv ~/.config/hypr/mono_slate/keybinds.lua.bak-mono-slate ~/.config/hypr/mono_slate/keybinds.lua
```
