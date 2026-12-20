#!/usr/bin/env bash
# Tests the keybind entry points (mono-slate-launcher, -clipboard, -notify,
# -session) and mono-slate-shell against stubs: Quickshell's `qs`, fuzzel, wofi,
# cliphist, wl-copy, wlogout, systemctl, swaync, swaync-client, waybar and
# notify-send. PATH holds only the stubs and a few core tools, and pgrep/pkill
# only see processes started from the stub directory, so whatever is installed
# or running on this machine can't change the result.
set -uo pipefail
# The scripts keep this PATH (stubs first) instead of putting /usr/bin first.
export MONO_SLATE_KEEP_PATH=1
cd "$(dirname "$0")/.." || exit 1
BIN="$PWD/bin"
T="$(mktemp -d)"
REAL_PKILL="$(type -P pkill)"
trap '"$REAL_PKILL" -f "$T/stub/" 2>/dev/null; rm -rf "$T"' EXIT
fail=0

check() {
    if [[ "$2" == "$3" ]]; then echo "  ok    $1"; else echo "  FAIL  $1: expected '$2', got '$3'"; fail=1; fi
}
has() {  # name needle haystack
    if [[ "$3" == *"$2"* ]]; then echo "  ok    $1"; else echo "  FAIL  $1: '$2' not in '$3'"; fail=1; fi
}
lacks() {  # name needle haystack
    if [[ "$3" != *"$2"* ]]; then echo "  ok    $1"; else echo "  FAIL  $1: '$2' in '$3'"; fail=1; fi
}

# Core tools only, plus the stubs. When `rm` is a wrapper that runs the next
# rm on PATH (a guard), that next one goes in sys2.
mkdir -p "$T/sys" "$T/sys2" "$T/stub" "$T/avail"
for tool in bash env date mkdir rm cat awk grep sed basename sleep seq ps timeout nohup setsid id \
            tr head tail wc ls chmod dirname touch ln cp; do
    ln -s "$(type -P "$tool")" "$T/sys/$tool"
done
ln -s "$(type -a -P rm | tail -n 1)" "$T/sys2/rm"
export REAL_PGREP="$(type -P pgrep)"
BASH_BIN="$(type -P bash)"
# sleep that takes whole seconds only, as some do: the scripts must not
# need fractions or "infinity".
REAL_SLEEP="$(type -P sleep)"; export REAL_SLEEP
mkdir -p "$T/stub"
printf '#!%s\n%s\n' "$(type -P bash)" 'case "$1" in '\'''\''|*[!0-9]*) echo "sleep: strtonum $1: invalid" >&2; exit 1 ;; esac
exec "$REAL_SLEEP" "$1"' >"$T/stub/sleep"
chmod +x "$T/stub/sleep"
export PATH="$T/stub:$T/sys:$T/sys2"
export HOME="$T/home" XDG_STATE_HOME="$T/state" XDG_CONFIG_HOME="$T/config" XDG_RUNTIME_DIR="$T"
export STUBLOG="$T/log" STUBDIR="$T/stub" QS_UP="$T/qs.pid"
mkdir -p "$HOME"
STATE="$XDG_STATE_HOME/mono-slate"
SETTINGS="$XDG_CONFIG_HOME/mono-slate/settings.json"

# Stubs are written to avail/; `have` puts them on PATH, `lack` takes them off.
stub() {  # name; body on stdin
    { printf '#!%s\n' "$BASH_BIN"; cat; } >"$T/avail/$1"
    chmod +x "$T/avail/$1"
}
have() { local n; for n; do ln -sf "$T/avail/$n" "$STUBDIR/$n"; done; }
lack() { local n; for n; do rm -f "$STUBDIR/$n"; done; }
log() { cat "$STUBLOG" 2>/dev/null; }
reset() { rm -f "$STUBLOG"; }

for n in notify-send wlogout systemctl swaync-client; do
    stub "$n" <<'EOF'
echo "$(basename "$0") $*" >>"$STUBLOG"
EOF
done
stub wl-copy <<'EOF'
echo "wl-copy [$*] $(cat)" >>"$STUBLOG"
EOF
# Pickers: log, then pick the first line (dmenu mode) or close (PICK_CANCEL).
for n in fuzzel wofi; do
    stub "$n" <<'EOF'
echo "$(basename "$0") $*" >>"$STUBLOG"
[[ -z "${PICK_CANCEL:-}" ]] || exit 1
[[ "$*" != *dmenu* ]] || head -n 1
EOF
done
stub cliphist <<'EOF'
echo "cliphist $1" >>"$STUBLOG"
case "$1" in
    list) printf '12\thello world\n7\tsecond\n' ;;
    decode) IFS= read -r line; printf 'decoded(%s)' "${line//$'\t'/|}" ;;
esac
EOF
# Daemons: real processes, so pgrep and pkill find them.
for n in waybar swaync qs-instance; do
    stub "$n" <<'EOF'
while :; do "$REAL_SLEEP" 0.1; done
EOF
done
cp "$T/avail/qs-instance" "$STUBDIR/qs-instance"
# Quickshell: the instance is a qs-instance process whose PID is in $QS_UP.
# QS_START_FAIL: launching fails. QS_HUNG: `qs kill` doesn't stop it.
# QS_SERVER: what `ipc call notifications active` answers.
stub qs <<'EOF'
echo "qs $*" >>"$STUBLOG"
up() {
    local pid stat
    pid="$(cat "$QS_UP" 2>/dev/null)" || return 1
    read -r stat < <(ps -o stat= -p "$pid" 2>/dev/null)
    [[ -n "$stat" && "$stat" != Z* ]]
}
case "$1" in
    list)
        if up; then printf '[\n    {\n        "id": "stub",\n        "pid": %s\n    }\n]\n' "$(cat "$QS_UP")"; fi
        exit 0 ;;
    kill)
        up || exit 255
        [[ -n "${QS_HUNG:-}" ]] || { kill "$(cat "$QS_UP")"; rm -f "$QS_UP"; }
        exit 0 ;;
esac
if [[ " $* " == *" ipc call "* ]]; then
    up || exit 255
    [[ "$*" != *"ipc call notifications active" ]] || echo "${QS_SERVER:-true}"
    exit 0
fi
if [[ " $* " == *" -d "* ]]; then
    [[ -z "${QS_START_FAIL:-}" ]] || exit 1
    up && exit 0
    "$STUBDIR/qs-instance" </dev/null >/dev/null 2>&1 &
    echo $! >"$QS_UP"
    exit 0
fi
exit 2
EOF
# pgrep/pkill: the real pgrep, keeping only processes started from stub/
# (a zombie has no command line, so a stopped daemon is gone at once).
stub pgrep <<'EOF'
found=1
for pid in $("$REAL_PGREP" "$@"); do
    if tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null | grep -qF "$STUBDIR/"; then
        echo "$pid"; found=0
    fi
done
exit $found
EOF
stub pkill <<'EOF'
pids="$("$STUBDIR/pgrep" "$@")" || exit 1
kill $pids
EOF
have pgrep pkill notify-send

shell_up() { "$T/avail/qs" -c mono-slate -n -d >/dev/null 2>&1; }
shell_down() { [[ ! -e "$QS_UP" ]] || kill "$(cat "$QS_UP")" 2>/dev/null; rm -f "$QS_UP"; }
running() { "$STUBDIR/pgrep" -x "$1" >/dev/null && echo yes || echo no; }

# ── Launcher (Super + E) ─────────────────────────────────────────────────────
echo "mono-slate-launcher"
L="$BIN/mono-slate-launcher"
have qs fuzzel wofi; shell_up; reset
"$L"
check "shell running: exit 0" "0" "$?"
has "shell running: toggles the launcher" "qs -c mono-slate ipc call launcher toggle" "$(log)"
lacks "shell running: no fallback" "fuzzel" "$(log)"
shell_down; reset
"$L"
check "no shell: exit 0" "0" "$?"
has "no shell: fuzzel" "fuzzel " "$(log)"
lack fuzzel; reset
"$L"
has "no shell, no fuzzel: wofi" "wofi --show drun" "$(log)"
lack wofi; reset
"$L"
check "nothing to open: exit 1" "1" "$?"
has "nothing to open: says so" "Launcher unavailable" "$(log)"
lack qs; have fuzzel; reset
"$L"
has "qs not installed: fuzzel" "fuzzel " "$(log)"

# ── Clipboard history (Super + V) ────────────────────────────────────────────
echo "mono-slate-clipboard"
C="$BIN/mono-slate-clipboard"
have qs cliphist fuzzel wofi wl-copy; shell_up; reset
"$C"
check "shell running: exit 0" "0" "$?"
has "shell running: launcher in clipboard mode" "qs -c mono-slate ipc call launcher clipboard" "$(log)"
lacks "shell running: cliphist untouched" "cliphist" "$(log)"
shell_down; reset
"$C"
check "no shell: exit 0" "0" "$?"
has "no shell: fuzzel picks" "fuzzel --dmenu --prompt Clipboard " "$(log)"
has "no shell: the whole line (ID too) is decoded and copied" "wl-copy [] decoded(12|hello world)" "$(log)"
reset
PICK_CANCEL=1 "$C"
check "picker closed: exit 0" "0" "$?"
lacks "picker closed: nothing copied" "wl-copy" "$(log)"
lack fuzzel; reset
"$C"
has "no fuzzel: wofi picks" "wofi -S dmenu --prompt Clipboard history" "$(log)"
has "no fuzzel: copied" "wl-copy [] decoded(12|hello world)" "$(log)"
lack wofi; reset
"$C"
check "no picker: exit 1" "1" "$?"
lacks "no picker: nothing copied" "wl-copy" "$(log)"
lack cliphist; have fuzzel; reset
"$C"
check "no cliphist: exit 1" "1" "$?"
lacks "no cliphist: no picker" "fuzzel" "$(log)"

# ── Notifications (Super + N, Super + Shift + N, Super + Ctrl + N) ───────────
echo "mono-slate-notify"
N="$BIN/mono-slate-notify"
have qs swaync-client swaync; shell_up
for pair in toggle:toggle dnd:dnd hide:hidePopups; do
    reset
    "$N" "${pair%%:*}"
    check "${pair%%:*}: exit 0" "0" "$?"
    has "${pair%%:*}: the shell's notifications.${pair#*:}" "qs -c mono-slate ipc call notifications ${pair#*:}" "$(log)"
done
lacks "shell owns notifications: SwayNC untouched" "swaync-client" "$(log)"
setsid -f swaync </dev/null >/dev/null 2>&1
for pair in toggle:-t dnd:-d hide:--hide-all; do
    reset
    QS_SERVER=false "$N" "${pair%%:*}"
    has "shell server off, SwayNC running: ${pair%%:*} → swaync-client ${pair#*:}" "swaync-client ${pair#*:}" "$(log)"
done
pkill -x swaync; reset
QS_SERVER=false "$N"
check "shell server off, SwayNC stopped: exit 1" "1" "$?"
lacks "shell server off, SwayNC stopped: SwayNC untouched" "swaync-client" "$(log)"
shell_down; reset
"$N"
check "no shell, no SwayNC: exit 1" "1" "$?"
setsid -f swaync </dev/null >/dev/null 2>&1; reset
"$N" dnd
has "no shell, SwayNC running: swaync-client -d" "swaync-client -d" "$(log)"
pkill -x swaync; lack swaync-client; reset
"$N"
check "nothing: exit 1" "1" "$?"
"$N" bogus 2>/dev/null
check "unknown action: exit 2" "2" "$?"

# ── Session menu (Super + M, power key) ──────────────────────────────────────
echo "mono-slate-session"
S="$BIN/mono-slate-session"
have qs wlogout systemctl; shell_up; reset
"$S"
check "shell running: exit 0" "0" "$?"
has "shell running: toggles the session menu" "qs -c mono-slate ipc call session toggle" "$(log)"
reset
"$S" --power-key
has "power key, shell running: the session menu" "qs -c mono-slate ipc call session toggle" "$(log)"
lacks "power key, shell running: no poweroff" "systemctl" "$(log)"
shell_down; reset
"$S"
has "no shell: wlogout" "wlogout " "$(log)"
lack wlogout; reset
"$S" --power-key
has "power key, no shell, no wlogout: power off" "systemctl poweroff" "$(log)"
reset
"$S"
check "Super + M, no shell, no wlogout: exit 1" "1" "$?"
has "Super + M, no shell, no wlogout: says so" "Session menu unavailable" "$(log)"
lacks "Super + M, no shell, no wlogout: no poweroff" "systemctl" "$(log)"
lack qs; reset
"$S" --power-key
has "power key, qs not installed: power off" "systemctl poweroff" "$(log)"

# ── mono-slate-shell ─────────────────────────────────────────────────────────
echo "mono-slate-shell"
SH="$BIN/mono-slate-shell"
have qs; lack waybar swaync
out="$("$SH" status)"
check "status, stopped: exit 1" "1" "$?"
check "status, stopped: says so" "stopped" "$out"
check "start" "started" "$("$SH" start)"
check "status, running" "running" "$("$SH" status)"
check "start again: no second instance" "already running" "$("$SH" start)"
reset
"$SH" diag >/dev/null
has "diag asks the shell" "qs -c mono-slate ipc call shell diagnostics" "$(log)"
pid="$(cat "$QS_UP")"
check "stop" "stopped" "$("$SH" stop)"
check "stop: the instance is gone" "no" "$(running qs-instance)"
check "stop again" "not running" "$("$SH" stop)"
check "restart, stopped" "not running started" "$("$SH" restart | tr '\n' ' ' | sed 's/ $//')"
check "restart, running" "stopped started" "$("$SH" restart | tr '\n' ' ' | sed 's/ $//')"
out="$(QS_HUNG=1 "$SH" stop)"
check "stop, hung instance: forced" "stopped (forced: instance was unresponsive)" "$out"
check "stop, hung instance: gone" "no" "$(running qs-instance)"

have swaync
"$SH" autostart
check "autostart: exit 0" "0" "$?"
has "autostart: shell started" "started" "$(cat "$STATE/autostart.log")"
check "autostart: SwayNC left off (the shell owns notifications)" "no" "$(running swaync)"
"$SH" stop >/dev/null
mkdir -p "$(dirname "$SETTINGS")"
echo '{"notifications": {"server": false}}' >"$SETTINGS"
"$SH" autostart
check "autostart, shell server off: exit 0" "0" "$?"
check "autostart, shell server off: SwayNC started" "yes" "$(running swaync)"
has "autostart, shell server off: logged" "swaync started (shell notifications disabled)" "$(cat "$STATE/autostart.log")"
pkill -x swaync; "$SH" stop >/dev/null; rm -f "$SETTINGS"

lack swaync; reset
QS_START_FAIL=1 "$SH" autostart
check "autostart, shell fails: exit 1" "1" "$?"
has "autostart, shell fails: logged" "shell failed to start" "$(cat "$STATE/autostart.log")"
has "autostart, shell fails, no stand-ins: says so" "No fallback bar is installed." "$(log)"
lack qs; have waybar; reset
"$SH" autostart
check "autostart, qs not installed: exit 1" "1" "$?"
check "autostart, qs not installed: Waybar started" "yes" "$(running waybar)"
has "autostart, qs not installed: says so" "Started Waybar instead." "$(log)"
pkill -x waybar
out="$("$SH" status 2>&1)"
check "status, qs not installed: exit 1" "1" "$?"
has "status, qs not installed: says so" "quickshell (qs) is not installed" "$out"

have qs; lack waybar swaync
out="$("$SH" use-waybar 2>&1)"
check "use-waybar, not installed: exit 1" "1" "$?"
has "use-waybar, not installed: says so" "waybar is not installed" "$out"
out="$("$SH" use-swaync 2>&1)"
check "use-swaync, not installed: exit 1" "1" "$?"
has "use-swaync, not installed: says so" "swaync is not installed" "$out"
have waybar
"$SH" start >/dev/null
out="$("$SH" use-waybar)"
has "use-waybar: Waybar started" "waybar started" "$out"
check "use-waybar: shell stopped" "no" "$(running qs-instance)"
check "use-waybar: Waybar runs" "yes" "$(running waybar)"
out="$("$SH" use-quickshell)"
has "use-quickshell: shell started" "started" "$out"
has "use-quickshell: Waybar stopped" "waybar stopped" "$out"
check "use-quickshell: Waybar gone" "no" "$(running waybar)"
have swaync; reset
out="$("$SH" use-swaync)"
has "use-swaync: shell server turned off first" "qs -c mono-slate ipc call notifications server false" "$(log)"
has "use-swaync: SwayNC started" "swaync started" "$out"
check "use-swaync: SwayNC runs" "yes" "$(running swaync)"
check "use-swaync: shell back up" "running" "$("$SH" status)"
reset
out="$("$SH" use-notifications)"
has "use-notifications: shell server on" "qs -c mono-slate ipc call notifications server true" "$(log)"
has "use-notifications: SwayNC stopped" "swaync stopped" "$out"
check "use-notifications: SwayNC gone" "no" "$(running swaync)"
has "use-notifications: shell re-checks the name" "qs -c mono-slate ipc call notifications refresh" "$(log)"
has "use-notifications: says so" "MONO SLATE now handles notifications." "$(log)"
"$SH" stop >/dev/null
"$SH" bogus >/dev/null
check "unknown command: usage, exit 2" "2" "$?"

echo "system tools first"
# A sed earlier on PATH (sbase, say) isn't used: the scripts put /usr/bin first.
mkdir -p "$T/early"
printf '#!%s\necho early-sed\n' "$BASH_BIN" >"$T/early/sed"; chmod +x "$T/early/sed"
out="$(env -u MONO_SLATE_KEEP_PATH PATH="$T/early:$PATH" "$BIN/mono-slate-media" bogus 2>&1)"
check "the system's sed, not the one first on PATH" "no|yes" \
    "$(grep -q early-sed <<<"$out" && echo yes || echo no)|$(grep -q "volume-up" <<<"$out" && echo yes || echo no)"

exit $fail
