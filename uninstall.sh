#!/usr/bin/env bash
# MONO SLATE — uninstaller. Stops the shell, restores Waybar, removes only the
# symlinks install.sh created (never real files). Backups are left in place.
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

if [[ -x "$REPO/bin/mono-slate-shell" ]] && command -v qs >/dev/null 2>&1; then
    "$REPO/bin/mono-slate-shell" use-waybar || true
fi

for dst in "$CONFIG_HOME/quickshell/mono-slate" "$HOME/.local/bin/mono-slate-shell" "$HOME/.local/bin/mono-slate-launcher" "$HOME/.local/bin/mono-slate-notify" "$HOME/.local/bin/mono-slate-media" "$HOME/.local/bin/mono-slate-session" "$HOME/.local/bin/mono-slate-lockinfo" "$HOME/.local/bin/mono-slate-clipboard" "$HOME/.icons/MonoSlate"; do
    if [[ -L "$dst" && "$(readlink -f -- "$dst")" == "$REPO"/* ]]; then
        rm -- "$dst"
        echo "removed  $dst"
    elif [[ -e "$dst" ]]; then
        echo "skipped  $dst (not a link into this checkout)"
    fi
done

echo
echo "User settings kept at $CONFIG_HOME/mono-slate/settings.json"
echo "Earlier backups: ${XDG_STATE_HOME:-$HOME/.local/state}/mono-slate/backups/"
