#!/usr/bin/env bash
# MONO SLATE — installer (Phase 1).
#
# Non-destructive. It only creates symlinks into this checkout:
#
#   ~/.config/quickshell/mono-slate   -> <repo>/quickshell/mono-slate
#   ~/.local/bin/mono-slate-shell     -> <repo>/bin/mono-slate-shell
#   ~/.local/bin/mono-slate-launcher  -> <repo>/bin/mono-slate-launcher
#   ~/.local/bin/mono-slate-notify    -> <repo>/bin/mono-slate-notify
#   ~/.local/bin/mono-slate-media     -> <repo>/bin/mono-slate-media
#   ~/.local/bin/mono-slate-session   -> <repo>/bin/mono-slate-session
#   ~/.local/bin/mono-slate-lockinfo  -> <repo>/bin/mono-slate-lockinfo
#   ~/.icons/MonoSlate                -> <repo>/dotfiles/icons/MonoSlate (cursors)
#
# Anything already at those paths is moved to a timestamped backup first.
# It does NOT edit Hyprland config, stop Waybar, or install packages.
#
#   ./install.sh            install
#   ./install.sh --check    report what would change, change nothing
#   ./uninstall.sh          undo
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP="${XDG_STATE_HOME:-$HOME/.local/state}/mono-slate/backups/$STAMP"
CHECK=0
[[ "${1:-}" == "--check" ]] && CHECK=1

LINKS=(
    "$REPO/quickshell/mono-slate|$CONFIG_HOME/quickshell/mono-slate"
    "$REPO/bin/mono-slate-shell|$HOME/.local/bin/mono-slate-shell"
    "$REPO/bin/mono-slate-launcher|$HOME/.local/bin/mono-slate-launcher"
    "$REPO/bin/mono-slate-notify|$HOME/.local/bin/mono-slate-notify"
    "$REPO/bin/mono-slate-media|$HOME/.local/bin/mono-slate-media"
    "$REPO/bin/mono-slate-session|$HOME/.local/bin/mono-slate-session"
    "$REPO/bin/mono-slate-lockinfo|$HOME/.local/bin/mono-slate-lockinfo"
    "$REPO/bin/mono-slate-clipboard|$HOME/.local/bin/mono-slate-clipboard"
    # Cursor theme. ~/.icons is the one folder every cursor loader searches
    # (libXcursor, GTK, Qt, Hyprland); the polish module selects it.
    "$REPO/dotfiles/icons/MonoSlate|$HOME/.icons/MonoSlate"
)

say() { printf '%s\n' "$*"; }

# ── Preflight ────────────────────────────────────────────────────────────
# Must run from a full checkout: the links point at files beside this script.
for pair in "${LINKS[@]}"; do
    src="${pair%%|*}"
    [[ -e "$src" ]] || {
        say "error: $src not found."
        say "Run install.sh from the complete MONO SLATE checkout, not a copied script."
        exit 1
    }
done

missing=()
command -v qs >/dev/null 2>&1 || missing+=("quickshell (qs)")
# Capture once: piping fc-list into `grep -q` under pipefail reports a false
# failure when grep exits early and fc-list gets SIGPIPE.
families="$(fc-list : family 2>/dev/null || true)"
for font in "Doto" "Noto Sans Mono" "Noto Sans" "Symbols Nerd Font Mono"; do
    grep -qiF -- "$font" <<<"$families" || missing+=("font: $font")
done
if ((${#missing[@]})); then
    say "warning: missing dependencies:"
    printf '  - %s\n' "${missing[@]}"
fi

# ── Links ────────────────────────────────────────────────────────────────
for pair in "${LINKS[@]}"; do
    src="${pair%%|*}"
    dst="${pair##*|}"

    if [[ -L "$dst" && "$(readlink -f -- "$dst")" == "$(readlink -f -- "$src")" ]]; then
        say "ok       $dst"
        continue
    fi

    if [[ -e "$dst" || -L "$dst" ]]; then
        say "backup   $dst -> $BACKUP/"
        if ((!CHECK)); then
            mkdir -p "$BACKUP"
            mv -- "$dst" "$BACKUP/"
        fi
    fi

    say "link     $dst -> $src"
    if ((!CHECK)); then
        mkdir -p -- "$(dirname -- "$dst")"
        ln -s -- "$src" "$dst"
    fi
done

((CHECK)) && { say "(check only, nothing changed)"; exit 0; }

cat <<EOF

Installed. Nothing is running yet and Waybar is untouched.

Try the shell in the current session (~/.local/bin is not on PATH by default):
  ~/.local/bin/mono-slate-shell use-quickshell   # stop Waybar, start MONO SLATE
  ~/.local/bin/mono-slate-shell use-waybar       # roll back instantly

Diagnostics:
  ~/.local/bin/mono-slate-shell diag
  ~/.local/bin/mono-slate-shell log
EOF
