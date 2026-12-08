#!/usr/bin/env bash
# MONO SLATE — retire legacy files that nothing uses anymore (opt-in).
#
# Nothing is deleted: files are MOVED into
#   ~/.local/state/mono-slate/retired/<timestamp>/<original path under $HOME>
# and `--restore` moves the latest batch back.
#
# Kept on purpose (they're fallbacks or still in use):
#   Waybar + config (login safety net, use-waybar; holds the caffeine script)
#   SwayNC + config (login fallback, use-swaync)
#   wlogout + config (Super+M fallback), Wofi + config (Super+V, launcher fallback)
#
# Retired:
#   swayosd      ~/.config/swayosd/, ~/.local/bin/mono-slate/start-osd
#                (the shell has the OSD; Phase 6 removed start-osd from autostart)
#   editor       *.~N~ editor backups in the desktop config folders
#   stale        backups from before MONO SLATE (hypr.backup-*, *.bak, *.bak-*)
#                excluding MONO SLATE's own *.bak-mono-slate / *.bak-phase* files
#
#   tools/retire-legacy.sh --check     list what would move
#   tools/retire-legacy.sh             move it
#   tools/retire-legacy.sh --restore   move the latest batch back
set -Eeuo pipefail

CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
ARCHIVE_ROOT="${XDG_STATE_HOME:-$HOME/.local/state}/mono-slate/retired"
AUTOSTART="$CFG/hypr/mono_slate/autostart.lua"

candidates() {
    # swayosd (only if autostart no longer starts it)
    if ! { [[ -f "$AUTOSTART" ]] && grep -Eq '^[[:space:]]*hl\.exec_cmd\(.*start-osd' "$AUTOSTART"; }; then
        [[ -e "$CFG/swayosd" ]] && echo "$CFG/swayosd"
        [[ -e "$HOME/.local/bin/mono-slate/start-osd" ]] && echo "$HOME/.local/bin/mono-slate/start-osd"
    fi

    # editor backups in desktop config folders
    local d
    for d in waybar wofi swaync swayosd wlogout ghostty hypr hypr/mono_slate gtk-3.0 gtk-4.0; do
        [[ -d "$CFG/$d" ]] || continue
        find "$CFG/$d" -maxdepth 1 -type f -name '*.~[0-9]*~' 2>/dev/null
    done
    find "$CFG" -maxdepth 1 -type f -name 'starship.toml.~[0-9]*~' 2>/dev/null

    # stale pre-MONO SLATE backups (never MONO SLATE's own rollback backups)
    find "$CFG" -maxdepth 1 -type d -name 'hypr.backup-*' 2>/dev/null
    for d in hypr hypr/mono_slate waybar; do
        [[ -d "$CFG/$d" ]] || continue
        find "$CFG/$d" -maxdepth 1 -type f \( -name '*.bak' -o -name '*.bak-*' \) \
            ! -name '*.bak-mono-slate' ! -name '*.bak-phase*' 2>/dev/null
    done
    [[ -e "$HOME/.local/bin/mono-slate/restore-wallpaper.bak" ]] && echo "$HOME/.local/bin/mono-slate/restore-wallpaper.bak"
    return 0
}

case "${1:-}" in
--restore)
    latest="$(ls -1d "$ARCHIVE_ROOT"/*/ 2>/dev/null | sort | tail -1)"
    [[ -n "$latest" ]] || { echo "nothing to restore"; exit 1; }
    (cd "$latest" && find . -mindepth 1 \( -type f -o -type l -o -type d -empty \) -print) | while IFS= read -r rel; do
        rel="${rel#./}"
        dst="$HOME/$rel"
        [[ -e "$dst" ]] && { echo "skip (exists): $dst"; continue; }
        mkdir -p -- "$(dirname -- "$dst")"
        mv -- "$latest/$rel" "$dst"
        echo "restored $dst"
    done
    find "$latest" -depth -type d -empty -delete
    exit 0 ;;
esac

# Drop entries inside another listed directory (it moves as a whole).
mapfile -t items < <(candidates | sort -u | awk '
    { for (i = 1; i <= n; i++) if (index($0, dirs[i] "/") == 1) next
      print; dirs[++n] = $0 }')
if ((${#items[@]} == 0)); then
    echo "nothing to retire"
    exit 0
fi

if [[ "${1:-}" == "--check" ]]; then
    printf 'would retire:\n'
    for f in "${items[@]}"; do printf '  %s\n' "${f/#$HOME/\~}"; done
    exit 0
fi

dest="$ARCHIVE_ROOT/$(date +%Y%m%d-%H%M%S)"
for f in "${items[@]}"; do
    case "$f" in "$HOME"/*) ;; *) echo "skip (outside \$HOME): $f"; continue ;; esac
    rel="${f#"$HOME"/}"
    mkdir -p -- "$dest/$(dirname -- "$rel")"
    mv -- "$f" "$dest/$rel"
    echo "retired ${f/#$HOME/\~}"
done
echo
echo "Archived in $dest"
echo "Undo: tools/retire-legacy.sh --restore"
