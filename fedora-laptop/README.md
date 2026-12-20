# MONO SLATE OLED — Fedora laptop edition

MONO SLATE for a Fedora laptop with an OLED panel and an AMD GPU, worked mostly from the
touchpad. A separate copy of the desktop's Hyprland setup (forked from MONO SLATE 1.3.1):
changes here don't reach the Gentoo desktop files outside this directory, or the other way
round. [PLAN.md](PLAN.md) has the decisions and what each phase built.

**Version 1.0.4** ([changelog](CHANGELOG.md)).

- **OLED**: true black everywhere (unlit pixels cost nothing and can't age), opaque shell
  surfaces, no shadows. The terminal is see-through with blur, as on the desktop. The bar stays,
  guarded: its contents drift a pixel or two every few minutes and dim when idle, and it slides
  away over fullscreen apps.
- **Touchpad first**: four-finger swipes and pinches for workspaces, Mission Control, the
  dashboard and the launcher; three-finger drag for windows and text.
- **Laptop**: battery, backlight and keyboard light, power profiles, lid, power key, idle and
  suspend on battery.

## Install

From a clone (`~/src/rice-mono-gentoo`, say):

```bash
cd ~/src/rice-mono-gentoo/fedora-laptop
```

```bash
./install.sh --check
```

`--check` lists missing packages with the `dnf` lines to install them (nothing is installed for
you; Quickshell comes from the `errornointernet/quickshell` COPR) and every file it would place.
The package names haven't been tried on Fedora yet: if `dnf` can't find one, search for it
(`dnf search`) and install that instead. Then:

```bash
./install.sh
```

It links the shell, the scripts (`~/.local/bin/mono-slate-*`), the Hyprland modules and the
cursor theme into this checkout, writes `~/.config/hypr/hyprland.lua` and `hyprlock.conf`, adds
the Ghostty theme to Ghostty's config, and moves anything already there into
`~/.local/state/mono-slate-oled/backups/<time>/` first. Log out and pick Hyprland at
the login screen.

- **Updating**: `git pull`. Linked files follow. Run `./install.sh` again when
  `./install.sh --check` shows `write` for `hyprland.lua` or `hyprlock.conf` (they are copies),
  and `mono-slate-shell restart` for the shell.
- **Undo**: `./uninstall.sh` (or `./install.sh --revert`) removes what the last install placed
  and puts back what it moved. Files you changed since are kept. Run it again to go back
  further.
- **This laptop's values**: `tools/probe.sh` reports the panel, lid switch, touchpad, backlight,
  battery, encoders and packages, and ends with the settings it suggests. Put them in
  `~/.config/hypr/user_settings.lua` (only what differs):

  ```lua
  return { panel = { scale = "1.25" }, lid = "Lid Switch" }
  ```

  Keys: `terminal`, `panel` (`output`, `mode`, `position`, `scale`), `lid`, `powerKeyMenu`,
  `gestures` (`fingers`, `distance`, `commit`, `pinch`); defaults in
  `dotfiles/hypr/mono_slate/settings.lua`. Your own Hyprland additions go in
  `~/.config/hypr/user.lua`, loaded last. Both survive updates.
- **Size**: the panel's scale defaults to `"fit"`, worked out from its pixel density so things
  come out about as big as on a 1080p desktop screen (a 14-inch 2.8K panel gets 1.5; Hyprland's
  own `"auto"` would pick 2). For bigger or smaller, set `panel.scale` to a number as above.
- **Ghostty**: `install.sh` adds `theme = mono-slate-oled` (to `config.ghostty`, or `config` if
  that's the only one) and comments out the colour and opacity keys that would override it; the
  font, padding and the rest of your settings stay. The theme gives a black background at 90 %
  with blur, and, where your config doesn't set them, Space Mono 11 and the desktop's padding.
  Open a new window to see it. If Space Mono is missing, `--check` says where to get it.
- **Cursor**: the `MonoSlate` theme, shared with the desktop (`../dotfiles/icons/MonoSlate`,
  linked to `~/.icons/MonoSlate`). Applies at the next login, or now with
  `hyprctl setcursor MonoSlate 24`.

## Wallpaper

The shell draws the wallpaper itself; nothing else to install. It starts true black (the
panel's pixels stay off). **Super + B** (or Settings → Desktop → Choose) opens the picker:

- **Black**, first;
- your pictures, from `~/Pictures/Wallpapers` (another folder: Settings → Desktop → Your
  wallpaper folder);
- four MONO SLATE ones made for OLED (`dotfiles/wallpapers`): dots on true black, one red mark.

Enter or a click sets it (the picker stays open to try others; Esc closes); it fades in and is
kept across logins. Settings → Desktop → Dim darkens it. A picture that can't be read leaves
the one shown. Rebuild the bundled ones with `tools/wallpapers/gen-wallpapers.py`.

## Touchpad

Four fingers, so three-finger drag keeps working. Swipes follow the fingers: let go past about
a third of the way and they finish, before that and they go back.

| Gesture | Does |
|---|---|
| Four fingers left / right | Previous / next workspace |
| Four fingers up | Closes the open panel; with none open, **Mission Control** |
| Four fingers down | Closes Mission Control; otherwise opens the dashboard |
| Four-finger pinch | Launcher; pinch again closes it |
| Four-finger spread | Maximize or restore the window |
| Super + four fingers left / right | Take the window to the previous / next workspace |
| Super + four fingers down | Close the window |
| Three-finger drag | Select text, drag files, move a window by its title bar |
| Super + three-finger drag | Move any window |
| Two-finger click / three-finger click | Right / middle click |
| Super + two-finger scroll | Through open workspaces |

Tap to click, natural scrolling, and no touchpad while you type.

## Mission Control

Four fingers up (or **Super + O**): every window of the workspace on screen, side by side and to
scale, with live pictures; this monitor's workspaces along the top.

- Click a window to go to it; middle-click it, or the × on hover, to close it.
- Drag a window onto a workspace to move it there (onto **NEW** for an empty one).
- Click a workspace to switch to it; the one on screen, Esc or a click on the background closes.
- Keys: arrows or Tab to pick, Enter to go, Delete to close, 1–9 and 0 for workspaces.

Settings → Overview turns off the live pictures (one still frame each, less power) or the
workspace strip.

## Keys

The desktop's binds, unchanged, so both machines work the same. Laptop additions are marked +.

| Keys | Does |
|---|---|
| Super + Q | Terminal |
| Super + Shift + Q | Scratchpad terminal (toggles) |
| Super + E | Launcher |
| Super + V | Clipboard history |
| Super + Space | Dashboard |
| Super + O + | Mission Control |
| Super + I | Settings |
| Super + B | Wallpapers |
| Super + M | Session menu |
| Super + L | Lock |
| Super + G | Game mode |
| Super + N / Shift + N / Ctrl + N | Notifications / Do Not Disturb / hide popups |
| Super + R | Close the window |
| Super + F / T | Fullscreen / float |
| Super + J / C | Toggle split / centre the window |
| Super + W A S D | Focus |
| Super + Shift + W A S D | Move the window |
| Super + Ctrl + W A S D | Resize (hold) |
| Super + 1–0 / Shift + 1–0 | Workspace / move the window there |
| Super + Tab | Previous workspace |
| Super + Ctrl + ← / → | Through open workspaces |
| Print / Shift + Print / Ctrl + Print | Screenshot: region / screen / edit |
| Super + P / Super + Shift + P + | Screenshot region / screen (no Print key) |
| Super + Print | Start or stop recording |
| Brightness keys + | Screen brightness (on the lock screen too) |
| Keyboard light keys + | Keyboard backlight |
| Volume, mic, media keys | Also Pause + |

## Power

- **Power key**: opens the session menu instead of switching off; on the lock screen it
  suspends. With the shell not running it switches off, as Fedora does. Holding it down still
  forces power off (firmware). `powerKeyMenu = false` in `user_settings.lua` turns this off.
- **Lid**: closed with an external screen connected, the panel turns off; opened, it comes
  back. With no external screen, closing locks, and logind suspends (Fedora's default).
- **Idle** (`dotfiles/hypr/hypridle.conf`, from the last input):

  | After | |
  |---|---|
  | 1 min | screen dims, keyboard light off |
  | 2.5 min | screens off |
  | 5 min | locked |
  | 15 min | suspended, on battery only |

  Locked by hand, the screens go off after 30 s. Video players and calls that ask not to
  idle hold all of this off; so does Caffeine in the dashboard.

## Checks

`tools/preview/check.sh` lints the shell, runs the script tests (brightness, caffeine, capture,
wrappers, idle, install), checks the Hyprland config against rules read from Hyprland's source
(with `lupa`), and renders every preview offscreen against mocks. Nothing here runs on the
laptop itself: [PLAN.md](PLAN.md#not-verified-here) lists what needs a first run there.
