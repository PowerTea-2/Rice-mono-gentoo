# Rollback

Every MONO SLATE change to your system is opt-in and reversible. Run the steps below in any order;
each one restores the backup it made.

## Right now, this session

```bash
~/.local/bin/mono-slate-shell use-waybar
```

```bash
~/.local/bin/mono-slate-shell use-swaync
```

The first stops the shell and starts Waybar. The second hands notifications back to SwayNC (run it
before `use-waybar` if the shell owns them).

## Permanently

| What | Undo |
|---|---|
| Login autostart (Phase 6) | `tools/hypr/phase6-autostart.sh --revert` |
| Super+M → session menu (Phase 5) | `tools/hypr/phase5-keybinds.sh --revert` |
| Volume/media/notification keys (Phase 4) | `tools/hypr/phase4-keybinds.sh --revert` |
| Super+E → launcher (Phase 2) | `mv ~/.config/hypr/mono_slate/keybinds.lua.bak-mono-slate ~/.config/hypr/mono_slate/keybinds.lua` |
| Ghostty + Starship theme | `tools/apply-terminal-theme.sh --revert` |
| Hyprlock theme | `tools/apply-hyprlock.sh --revert` |
| Retired legacy files | `tools/retire-legacy.sh --restore` |
| Symlinks (shell, wrappers) | `./uninstall.sh` |

Keybind reverts restore the file as it was before *that* phase. If you revert several, go from the
newest phase to the oldest (6, 5, 4, then Super+E).

## What stays installed regardless

Waybar, SwayNC, wlogout and Wofi (and their configs) are deliberately kept: they are the automatic
fallbacks. `mono-slate-shell autostart` starts Waybar + SwayNC if the shell fails at login, Super+E
falls back to Wofi, and Super+M falls back to wlogout. Your caffeine script stays in
`~/.config/waybar/scripts/`.

Your settings (`~/.config/mono-slate/settings.json`) and launcher history
(`~/.local/state/mono-slate/launcher.json`) are never removed.

## Optional: SwayOSD package

SwayOSD's binary was already missing at audit time, and nothing uses it now. Removing the package is
your call:

```bash
sudo emerge --ask --deselect gui-apps/swayosd && sudo emerge --ask --depclean
```
