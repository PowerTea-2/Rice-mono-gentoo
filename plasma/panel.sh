#!/usr/bin/env bash
# MONO SLATE for Plasma: panel layout.
#
# Installs the MONO SLATE widgets and launcher icon, then rebuilds the panels
# to mirror the Quickshell bar:
#
#   top bar  launcher · desktop dots · window title · clock · CPU/RAM/GPU · tray
#   dock     the bottom panel keeps only its task manager: centred, floating,
#            sized to its icons, moving away from windows that cover it
#
# Croatian holidays are turned on in the clock's calendar if no holiday region
# is set yet (like the bar's calendar).
#
# Run it inside the Plasma session. Every file it touches is copied to
# ~/.local/state/mono-slate/plasma-backups/panel-<timestamp>/ first; panels
# that already exist other than the bottom one are left alone.
#
#   plasma/panel.sh            apply
#   plasma/panel.sh --check    show the current panels and what would change
#   plasma/panel.sh --revert   restore the panels from before the last run
#                              (restarts Plasma's shell)
set -Eeuo pipefail

REPO="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PLASMA="$REPO/plasma"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
BACKUPS="${XDG_STATE_HOME:-$HOME/.local/state}/mono-slate/plasma-backups"
STAMP="$(date +%Y%m%d-%H%M%S)"

MODE=apply
case "${1:-}" in
    --check) MODE=check ;;
    --revert) MODE=revert ;;
    "") ;;
    *) echo "usage: plasma/panel.sh [--check|--revert]"; exit 2 ;;
esac

say() { printf '%s\n' "$*"; }

APPLETSRC="$CONFIG_HOME/plasma-org.kde.plasma.desktop-appletsrc"
SHELLRC="$CONFIG_HOME/plasmashellrc"
HOLIDAYS="$CONFIG_HOME/plasma_calendar_holiday_regions"
ICON_SRC="$PLASMA/icons/mono-slate-launcher.svg"
ICON_DST="$DATA_HOME/icons/hicolor/scalable/apps/mono-slate-launcher.svg"
WIDGET_SRC="$PLASMA/plasmoids"
WIDGET_DST="$DATA_HOME/plasma/plasmoids"
HOLIDAY_REGION=hr_hr

# Files this script may create or change.
TOUCHED=("$APPLETSRC" "$SHELLRC" "$HOLIDAYS" "$ICON_DST")
mapfile -t WIDGET_FILES < <(cd "$WIDGET_SRC" && find . -type f | sed 's#^\./##' | sort)
for f in "${WIDGET_FILES[@]}"; do TOUCHED+=("$WIDGET_DST/$f"); done
mapfile -t WIDGET_IDS < <(cd "$WIDGET_SRC" && find . -mindepth 1 -maxdepth 1 -type d | sed 's#^\./##' | sort)

# ── Plasma's shell over D-Bus ────────────────────────────────────────────
shell_running() {
    dbus-send --session --print-reply --dest=org.freedesktop.DBus /org/freedesktop/DBus \
        org.freedesktop.DBus.NameHasOwner string:org.kde.plasmashell 2>/dev/null | grep -q 'boolean true'
}

# evaluate FILE: run a Plasma desktop script, print what it prints.
evaluate() {
    dbus-send --session --print-reply=literal --reply-timeout=60000 --dest=org.kde.plasmashell \
        /PlasmaShell org.kde.PlasmaShell.evaluateScript "string:$(cat -- "$1")"
}

quit_shell() {
    kquitapp6 plasmashell >/dev/null 2>&1 || true
    for _ in $(seq 50); do shell_running || return 0; sleep 0.2; done
    say "error: plasmashell did not quit."
    exit 1
}

start_shell() {
    if command -v kstart >/dev/null 2>&1; then
        kstart plasmashell >/dev/null 2>&1
    else
        setsid -f plasmashell >/dev/null 2>&1
    fi
    # Wait until it answers scripts, then give the panels a moment to load.
    local probe
    probe="$(mktemp)"
    echo 'print("ready")' > "$probe"
    for _ in $(seq 100); do
        if evaluate "$probe" 2>/dev/null | grep -q ready; then
            rm -f -- "$probe"
            sleep 2
            return 0
        fi
        sleep 0.3
    done
    rm -f -- "$probe"
    say "error: plasmashell did not come back; start it with: kstart plasmashell"
    exit 1
}

# Read-only scripts: list the panels; find a top panel in the bar's place.
LIST_SCRIPT="$(mktemp)"
BLOCKER_SCRIPT="$(mktemp)"
trap 'rm -f -- "$LIST_SCRIPT" "$BLOCKER_SCRIPT"' EXIT
cat > "$BLOCKER_SCRIPT" <<'EOF'
for (const p of panels()) {
    if (p.location === "top" && p.screen === 0
            && !p.widgets().some(w => w.type.startsWith("org.monoslate."))) {
        print("blocked");
    }
}
EOF
cat > "$LIST_SCRIPT" <<'EOF'
for (const p of panels()) {
    print("  " + p.location + " panel (screen " + p.screen + "): "
          + p.widgets().map(w => w.type.replace("org.kde.plasma.", "")).join(", ") + "\n");
}
EOF

# ── Revert ───────────────────────────────────────────────────────────────
if [[ $MODE == revert ]]; then
    last="$(find "$BACKUPS" -mindepth 1 -maxdepth 1 -type d -name 'panel-2*' 2>/dev/null | sort | tail -1)"
    [[ -n "$last" && -f "$last/manifest" ]] || { say "No panel backup found in $BACKUPS."; exit 1; }
    say "Restoring $last"
    # The shell writes its layout when it quits, so stop it first.
    was_running=0
    if shell_running; then was_running=1; quit_shell; fi
    widgets_removed=0
    while IFS='|' read -r state path; do
        if [[ $state == present ]]; then
            install -Dm644 -- "$last/files$path" "$path"
            say "restored $path"
        elif [[ -e "$path" ]]; then
            rm -f -- "$path"
            if [[ $path == "$WIDGET_DST"/* ]]; then
                widgets_removed=$((widgets_removed + 1))
            else
                say "removed  $path"
            fi
        fi
    done < "$last/manifest"
    ((widgets_removed)) && say "removed  $widgets_removed widget files from $WIDGET_DST"
    for id in "${WIDGET_IDS[@]}"; do
        [[ -d "$WIDGET_DST/$id" ]] && find "$WIDGET_DST/$id" -depth -type d -empty -delete
    done
    ((was_running)) && start_shell
    mv -- "$last" "$BACKUPS/reverted-$(basename "$last")"
    left="$(find "$BACKUPS" -mindepth 1 -maxdepth 1 -type d -name 'panel-2*' | wc -l)"
    ((left)) && say "$left earlier run(s) left; run --revert again to step further back."
    say "Done."
    exit 0
fi

# ── Preflight ────────────────────────────────────────────────────────────
python3 "$PLASMA/tools/gen-plasmoids.py" --check >/dev/null || {
    say "error: generated files are stale. Run: python3 plasma/tools/gen-plasmoids.py"
    exit 1
}
for cmd in dbus-send kwriteconfig6 kreadconfig6; do
    command -v "$cmd" >/dev/null 2>&1 || { say "error: $cmd not found."; exit 1; }
done
shell_running || { say "error: Plasma's shell isn't running. Run this inside the Plasma session."; exit 1; }
if evaluate "$BLOCKER_SCRIPT" | grep -q blocked; then
    say "error: there is already a top panel on the main screen. Remove or move it first"
    say "(right-click it, Show Panel Configuration), then re-run."
    exit 1
fi

families="$(fc-list : family 2>/dev/null || true)"
grep -qi '^Doto' <<<"$families" || say "warning: font 'Doto' not found; the clock falls back to the UI font."
regions="$(kreadconfig6 --file plasma_calendar_holiday_regions --group General --key selectedRegions 2>/dev/null || true)"

# Widget files that are new or differ: Plasma only loads them on start.
changed=0
for f in "${WIDGET_FILES[@]}"; do
    cmp -s -- "$WIDGET_SRC/$f" "$WIDGET_DST/$f" || { changed=1; break; }
done

# ── Check ────────────────────────────────────────────────────────────────
if [[ $MODE == check ]]; then
    say "Would back up to $BACKUPS/panel-$STAMP:"
    for p in "${TOUCHED[@]}"; do
        [[ $p == "$WIDGET_DST"/* ]] && continue
        if [[ -e "$p" ]]; then say "  $p"; else say "  $p (new)"; fi
    done
    say "  ${#WIDGET_FILES[@]} widget files in $WIDGET_DST (${WIDGET_IDS[*]})"
    say ""
    say "Panels now:"
    evaluate "$LIST_SCRIPT"
    say ""
    say "Would make:"
    say "  top panel (screen 0): kickoff, monoslate.dots, monoslate.windowtitle, panelspacer,"
    say "    monoslate.clock, panelspacer, monoslate.stats, systemtray"
    say "  bottom panel (screen 0): its task manager only; floating, centred, dodge windows"
    ((changed)) && say "Widgets new or updated: Plasma's shell restarts once to load them."
    say "Holiday regions  ${regions:-none} -> ${regions:-$HOLIDAY_REGION}"
    exit 0
fi

# ── Apply ────────────────────────────────────────────────────────────────
backup="$BACKUPS/panel-$STAMP"
mkdir -p "$backup/files"
: > "$backup/manifest"
for p in "${TOUCHED[@]}"; do
    if [[ -e "$p" ]]; then
        install -Dm644 -- "$p" "$backup/files$p"
        echo "present|$p" >> "$backup/manifest"
    else
        echo "absent|$p" >> "$backup/manifest"
    fi
done
say "backup   $backup"

for f in "${WIDGET_FILES[@]}"; do
    install -Dm644 "$WIDGET_SRC/$f" "$WIDGET_DST/$f"
done
install -Dm644 "$ICON_SRC" "$ICON_DST"
say "widgets  ${WIDGET_IDS[*]}"

if ((changed)); then
    say "restarting Plasma's shell to load the widgets…"
    quit_shell
    start_shell
fi

if [[ -z "$regions" ]]; then
    kwriteconfig6 --file plasma_calendar_holiday_regions --group General --key selectedRegions \
        --notify "$HOLIDAY_REGION"
    say "holidays $HOLIDAY_REGION"
fi

layout="$(mktemp)"
sed "s#@ICON@#$ICON_DST#" "$PLASMA/panel/layout.js" > "$layout"
out="$(evaluate "$layout")" || { rm -f -- "$layout"; say "error: Plasma refused the layout script."; exit 1; }
rm -f -- "$layout"
while IFS= read -r line; do say "  $line"; done <<<"$out"
if grep -q '^ *error:' <<<"$out"; then
    say "The panels were not changed. Undo the rest: plasma/panel.sh --revert"
    exit 1
fi

say ""
say "Done. Undo: plasma/panel.sh --revert"
