#!/usr/bin/env bash
# MONO SLATE — terminal theme (Ghostty + Starship), opt-in.
#
# Ghostty:
#   - links dotfiles/ghostty/themes/mono-slate into ~/.config/ghostty/themes/
#   - in config.ghostty, comments out the colour keys the theme now provides
#     (explicit keys would override a theme) and adds `theme = mono-slate`.
#     Font, padding, cursor style, notifications etc. are left untouched.
# Starship:
#   - links ~/.config/starship.toml to dotfiles/starship/starship.toml
#
# Backups are written first; --revert restores them.
#
#   tools/apply-terminal-theme.sh            apply
#   tools/apply-terminal-theme.sh --check    show what would change
#   tools/apply-terminal-theme.sh --revert   restore backups
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
CFG="${XDG_CONFIG_HOME:-$HOME/.config}"
GHOSTTY="$CFG/ghostty/config.ghostty"
THEME_DST="$CFG/ghostty/themes/mono-slate"
STARSHIP="$CFG/starship.toml"
TAG="bak-mono-slate"

COLOR_KEYS='background|foreground|cursor-color|cursor-text|selection-background|selection-foreground|palette'

case "${1:-}" in
--revert)
    [[ -f "$GHOSTTY.$TAG" ]] && mv -- "$GHOSTTY.$TAG" "$GHOSTTY" && echo "restored $GHOSTTY"
    [[ -L "$THEME_DST" ]] && rm -- "$THEME_DST" && echo "removed $THEME_DST"
    if [[ -e "$STARSHIP.$TAG" || -L "$STARSHIP.$TAG" ]]; then
        rm -f -- "$STARSHIP" && mv -- "$STARSHIP.$TAG" "$STARSHIP" && echo "restored $STARSHIP"
    fi
    exit 0 ;;
esac

CHECK=0
[[ "${1:-}" == "--check" ]] && CHECK=1

# ── Ghostty ───────────────────────────────────────────────────────────────
if [[ -f "$GHOSTTY" ]]; then
    new="$(sed -E "s/^([[:space:]]*($COLOR_KEYS)[[:space:]]*=)/# (mono-slate theme) \1/" "$GHOSTTY")"
    if ! grep -qE '^[[:space:]]*theme[[:space:]]*=' <<<"$new"; then
        new="$new"$'\n\n# MONO SLATE\ntheme = mono-slate'
    fi
    if [[ "$new" == "$(cat "$GHOSTTY")" ]]; then
        echo "ghostty: already themed"
    elif ((CHECK)); then
        echo "── $GHOSTTY"
        diff <(cat "$GHOSTTY") <(printf '%s\n' "$new") || true
    else
        [[ -f "$GHOSTTY.$TAG" ]] || cp -- "$GHOSTTY" "$GHOSTTY.$TAG"
        printf '%s\n' "$new" > "$GHOSTTY"
        echo "ghostty: updated $GHOSTTY (backup: $GHOSTTY.$TAG)"
    fi
else
    echo "ghostty: $GHOSTTY not found, skipping config edit"
fi

if [[ -L "$THEME_DST" && "$(readlink -f -- "$THEME_DST")" == "$REPO/dotfiles/ghostty/themes/mono-slate" ]]; then
    echo "ghostty: theme already linked"
elif ((CHECK)); then
    echo "ghostty: would link $THEME_DST"
else
    mkdir -p -- "$(dirname -- "$THEME_DST")"
    [[ -e "$THEME_DST" && ! -L "$THEME_DST" ]] && mv -- "$THEME_DST" "$THEME_DST.$TAG"
    ln -sfn -- "$REPO/dotfiles/ghostty/themes/mono-slate" "$THEME_DST"
    echo "ghostty: linked theme"
fi

# ── Starship ──────────────────────────────────────────────────────────────
if [[ -L "$STARSHIP" && "$(readlink -f -- "$STARSHIP")" == "$REPO/dotfiles/starship/starship.toml" ]]; then
    echo "starship: already linked"
elif ((CHECK)); then
    echo "starship: would back up $STARSHIP and link the MONO SLATE prompt"
else
    if [[ -e "$STARSHIP" || -L "$STARSHIP" ]]; then
        [[ -e "$STARSHIP.$TAG" || -L "$STARSHIP.$TAG" ]] || mv -- "$STARSHIP" "$STARSHIP.$TAG"
        rm -f -- "$STARSHIP"
    fi
    ln -s -- "$REPO/dotfiles/starship/starship.toml" "$STARSHIP"
    echo "starship: linked (backup: $STARSHIP.$TAG)"
fi

((CHECK)) && echo "(check only, nothing changed)" || echo "Open a new Ghostty window (or reload its config) to see it."
