#!/usr/bin/env bash
# MONO SLATE OLED (Fedora laptop) — undo the last ./install.sh.
#
#   ./uninstall.sh           undo it
#   ./uninstall.sh --check   say what it would do; change nothing
#
# Reads the newest manifest in ~/.local/state/mono-slate-oled/backups/:
# removes what that install placed (links into this checkout; written
# files only while they're as written) and moves back what it set aside.
# Run it again to undo the install before that. Settings
# (~/.config/mono-slate/settings.json, ~/.config/hypr/user*.lua) stay.
set -Eeuo pipefail
# Fedora's own tools first: a sed, grep, find or sleep earlier on PATH (sbase,
# busybox, ...) can lack the options used here. Tests set MONO_SLATE_KEEP_PATH.
[[ -n "${MONO_SLATE_KEEP_PATH:-}" ]] || PATH="/usr/bin:/bin:$PATH"

LAPTOP="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/mono-slate-oled"
CHECK=0
case "${1:-}" in
    "") ;;
    --check) CHECK=1 ;;
    *) sed -n '2,5p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

say() { printf '%s\n' "$*"; }

manifest="$(ls -1d "$STATE"/backups/*/manifest 2>/dev/null | sort | tail -n 1 || true)"
if [[ -z "$manifest" ]]; then
    say "Nothing to undo: no install manifest in $STATE/backups/."
    exit 0
fi
say "Undoing $(dirname -- "$manifest")"

# As install.sh writes them (keep the two in step).
GHOSTTY_KEYS='background|foreground|cursor-color|cursor-text|selection-background|selection-foreground|palette|background-opacity|background-blur|theme'
GHOSTTY_THEME='theme = mono-slate-oled'

ghostty_conf() {  # your config (- for none), and "theme" if it gets the theme line
    if [[ "$1" != - ]]; then
        # Options before the operands: some seds read a -- after the script
        # as a file name.
        sed -E -e "/^[[:space:]]*${GHOSTTY_THEME}[[:space:]]*\$/!s/^([[:space:]]*($GHOSTTY_KEYS)[[:space:]]*=)/# (mono-slate-oled) \1/" -- "$1" || return
    fi
    if [[ "${2:-}" == theme ]] && ! { [[ "$1" != - ]] && grep -qxE -e "[[:space:]]*${GHOSTTY_THEME}[[:space:]]*" -- "$1"; }; then
        [[ "$1" != - && -s "$1" ]] && printf '\n'
        printf '%s\n' "# MONO SLATE OLED: colours, see-through background, font and padding" "$GHOSTTY_THEME"
    fi
}

content() {  # kind source
    case "$1" in
        copy) cat -- "$2" ;;
        render) sed -e "s|@HOME@|$HOME|g" -e "s|@REPO@|$LAPTOP|g" -- "$2" ;;
        ghostty) ghostty_conf "$2" ;;
        ghostty-theme) ghostty_conf "$2" theme ;;
    esac
}

# Placed files first (newest last in the manifest, so walk it backwards).
mapfile -t lines < <(tac -- "$manifest")
for line in "${lines[@]}"; do
    IFS='|' read -r what a b c <<<"$line"
    [[ "$what" == placed ]] || continue
    kind="$a" src="$b" dst="$c"
    if [[ "$kind" == link ]]; then
        if [[ -L "$dst" && "$(readlink -- "$dst")" == "$src" ]]; then
            say "  remove   $dst"
            ((CHECK)) || rm -- "$dst"
        elif [[ -e "$dst" || -L "$dst" ]]; then
            say "  keep     $dst (no longer the link install.sh made)"
        fi
    elif [[ -f "$dst" && ! -L "$dst" ]]; then
        if [[ -e "$src" || "$src" == - ]] && cmp -s -- "$dst" <(content "$kind" "$src"); then
            say "  remove   $dst"
            ((CHECK)) || rm -- "$dst"
        else
            say "  keep     $dst (changed since install)"
        fi
    fi
done

# Then what was there before.
for line in "${lines[@]}"; do
    IFS='|' read -r what dst saved _ <<<"$line"
    [[ "$what" == moved ]] || continue
    if [[ -e "$dst" || -L "$dst" ]]; then
        say "  keep     $dst (in the way; the old one stays at $saved)"
    elif [[ -e "$saved" || -L "$saved" ]]; then
        say "  restore  $dst"
        if ((!CHECK)); then
            mkdir -p -- "$(dirname -- "$dst")"
            mv -- "$saved" "$dst"
        fi
    fi
done

if ((CHECK)); then
    say "(check only, nothing changed)"
    exit 0
fi
mv -- "$manifest" "$manifest.undone"
say "Done. Log out of Hyprland for the old config to take over."
