#!/usr/bin/env bash
# Tests bin/mono-slate-capture and bin/mono-slate-record against stubs for
# grim, slurp, wl-copy, satty, swappy, hyprctl, pactl, ffmpeg, wf-recorder and
# notify-send. PATH holds only the stubs and a few core tools, so whatever is
# installed on this machine can't change the result.
set -uo pipefail
# The scripts keep this PATH (stubs first) instead of putting /usr/bin first.
export MONO_SLATE_KEEP_PATH=1
cd "$(dirname "$0")/.." || exit 1
CAPTURE="$PWD/bin/mono-slate-capture"
RECORD="$PWD/bin/mono-slate-record"
T="$(mktemp -d)"
trap 'pkill -INT -f "$T/stub/wf-recorder" 2>/dev/null; rm -rf "$T"' EXIT
fail=0

check() {
    if [[ "$2" == "$3" ]]; then echo "  ok    $1"; else echo "  FAIL  $1: expected '$2', got '$3'"; fail=1; fi
}
has() {  # name needle haystack
    if [[ "$3" == *"$2"* ]]; then echo "  ok    $1"; else echo "  FAIL  $1: '$2' not in '$3'"; fail=1; fi
}

# Core tools only, plus the stubs. When `rm` is a wrapper that runs the next
# rm on PATH (a guard), that next one goes in sys2.
mkdir -p "$T/sys" "$T/sys2" "$T/stub"
for tool in bash env date mkdir rm cat python3 awk grep sed basename sleep seq ps flock timeout nohup setsid id \
            pgrep pkill tr head tail wc ls chmod dirname touch; do
    ln -s "$(type -P "$tool")" "$T/sys/$tool"
done
ln -s "$(type -a -P rm | tail -n 1)" "$T/sys2/rm"
# sleep that takes whole seconds only, as some do: the scripts must not
# need fractions or "infinity".
REAL_SLEEP="$(type -P sleep)"; export REAL_SLEEP
mkdir -p "$T/stub"
printf '#!%s\n%s\n' "$(type -P bash)" 'case "$1" in '\'''\''|*[!0-9]*) echo "sleep: strtonum $1: invalid" >&2; exit 1 ;; esac
exec "$REAL_SLEEP" "$1"' >"$T/stub/sleep"
chmod +x "$T/stub/sleep"
export PATH="$T/stub:$T/sys:$T/sys2"
export HOME="$T/home" XDG_STATE_HOME="$T/state" XDG_CONFIG_HOME="$T/config" XDG_RUNTIME_DIR="$T"
export STUBLOG="$T/log"
mkdir -p "$HOME"

stub() {  # name body
    printf '#!%s\n%s\n' "$(command -v bash)" "$2" >"$T/stub/$1"
    chmod +x "$T/stub/$1"
}
stub notify-send 'echo "notify $*" >>"$STUBLOG"'
stub hyprctl 'echo "[{\"name\":\"HDMI-A-1\",\"focused\":false},{\"name\":\"eDP-1\",\"focused\":true}]"'
stub slurp 'if [[ -n "${SLURP_CANCEL:-}" ]]; then exit 1; fi; echo "10,20 300x200"'
stub grim 'echo "grim $*" >>"$STUBLOG"; out="${@: -1}"; if [[ "$out" == - ]]; then printf PNGDATA; else printf PNGDATA >"$out"; fi'
stub wl-copy 'echo "wl-copy $* $(cat)" >>"$STUBLOG"'
log() { cat "$STUBLOG" 2>/dev/null; }
reset() { rm -f "$STUBLOG"; }
# A process that has exited but not yet been reaped (a zombie) counts as gone:
# the stopped recorder is an orphan, and its new parent reaps it when it gets
# round to it.
state() {
    local stat
    read -r stat < <(ps -o stat= -p "$1" 2>/dev/null)
    [[ -n "$stat" && "$stat" != Z* ]] && echo alive || echo gone
}

# ── Screenshots ──────────────────────────────────────────────────────────────
echo "mono-slate-capture"
export MONO_SLATE_SCREENSHOTS="$T/shots"
reset
"$CAPTURE" region
check "region: exit 0" "0" "$?"
shot="$(ls "$T/shots")"
check "region: one PNG saved" "1" "$(ls "$T/shots" | wc -l | tr -d ' ')"
has "region: grim gets the selection" "grim -g 10,20 300x200 $T/shots/$shot" "$(log)"
has "region: copied as PNG" "wl-copy --type image/png PNGDATA" "$(log)"
has "region: notified" "Screenshot saved and copied $shot" "$(log)"

reset; rm -f "$T"/shots/*
SLURP_CANCEL=1 "$CAPTURE" region
check "region cancelled: exit 0" "0" "$?"
check "region cancelled: nothing saved" "0" "$(ls "$T/shots" | wc -l | tr -d ' ')"
check "region cancelled: no notification" "" "$(log)"

reset
"$CAPTURE" full
has "full: the focused monitor only" "grim -o eDP-1 $T/shots/" "$(log)"
has "full: copied" "wl-copy --type image/png PNGDATA" "$(log)"

reset; rm -f "$T"/shots/*
"$CAPTURE" edit
check "edit without an editor: exit 1" "1" "$?"
has "edit without an editor: says so" "No screenshot editor" "$(log)"

stub satty 'echo "satty $*" >>"$STUBLOG"; data="$(cat)"; out=""; while [[ $# -gt 0 ]]; do [[ "$1" == --output-filename ]] && out="$2"; shift; done; printf "%s-EDITED" "$data" >"$out"'
reset
"$CAPTURE" edit
shot="$(ls "$T/shots")"
has "edit: satty gets the selection on stdin" "satty --filename - --output-filename $T/shots/$shot --early-exit" "$(log)"
has "edit: the edited image is copied" "wl-copy --type image/png PNGDATA-EDITED" "$(log)"
has "edit: notified" "Edited screenshot saved and copied" "$(log)"

stub satty 'cat >/dev/null'   # closed without saving
reset; rm -f "$T"/shots/*
"$CAPTURE" edit
check "edit closed without saving: nothing kept" "0" "$(ls "$T/shots" | wc -l | tr -d ' ')"
check "edit closed without saving: nothing copied" "" "$(log | grep -E '^(wl-copy|notify)')"
rm "$T/stub/satty"

"$CAPTURE" bogus >/dev/null
check "unknown mode: usage, exit 2" "2" "$?"

# ── Recording ────────────────────────────────────────────────────────────────
echo "mono-slate-record"
cat >"$T/stub/wf-recorder" <<STUB
#!$(command -v python3)
import os, signal, sys, time
args = sys.argv[1:]
with open(os.environ["STUBLOG"], "a") as f: f.write("wf-recorder " + " ".join(args) + "\n")
opt = dict(a[2:].split("=", 1) for a in args if a.startswith("--") and "=" in a)
if opt.get("codec") in os.environ.get("WF_FAIL", "").split():
    sys.exit(1)
def stop(*_):
    open(opt["file"], "w").write("VIDEO")
    sys.exit(0)
signal.signal(signal.SIGINT, stop)
while True: time.sleep(0.05)
STUB
chmod +x "$T/stub/wf-recorder"
stub pactl 'case "$1 $2" in "get-default-sink "*) echo sink0 ;; "list short") printf "1\tsink0.monitor\tPipeWire\n2\tmic0\tPipeWire\n" ;; esac'
stub ffmpeg 'printf " V....D libx264              H.264\n V....D libvpx-vp9           VP9\n A....D libopus              Opus\n"'
PIDFILE="$T/state/mono-slate/wf-recorder.pid"

reset
"$RECORD"
check "start: exit 0" "0" "$?"
pid="$(sed -n 1p "$PIDFILE" 2>/dev/null)"
file="$(sed -n 2p "$PIDFILE" 2>/dev/null)"
check "start: the recorder runs" "wf-recorder" "$(cat "/proc/$pid/comm" 2>/dev/null)"
has "start: saved to ~/Videos/Recordings" "$HOME/Videos/Recordings/Recording_" "$file"
args="$(grep '^wf-recorder' "$STUBLOG")"
has "start: encoders ffmpeg lacks are skipped (libx264 first)" "--codec=libx264" "$args"
check "start: one attempt" "1" "$(grep -c '^wf-recorder' "$STUBLOG")"
has "start: focused monitor" "--output=eDP-1" "$args"
has "start: desktop audio from the default output" "--audio=sink0.monitor" "$args"
has "start: libopus when ffmpeg has no aac" "--audio-codec=libopus" "$args"
has "start: notified" "Recording started" "$(log)"

reset
"$RECORD"
check "stop: exit 0" "0" "$?"
check "stop: recorder gone" "gone" "$(state "$pid")"
check "stop: state cleared" "no" "$([[ -e "$PIDFILE" ]] && echo yes || echo no)"
check "stop: file finalised" "VIDEO" "$(cat "$file" 2>/dev/null)"
has "stop: notified" "Recording saved $(basename "$file")" "$(log)"

# Hardware encoders failing at start fall through to software; no ffmpeg CLI
# means every candidate is tried.
rm "$T/stub/ffmpeg"
mkdir -p "$XDG_CONFIG_HOME/mono-slate"
echo '{"recording": {"folder": "~/Clips"}}' >"$XDG_CONFIG_HOME/mono-slate/settings.json"
reset
WF_FAIL="h264_vaapi av1_vaapi" "$RECORD"
check "fallback: exit 0" "0" "$?"
check "fallback: three attempts" "3" "$(grep -c '^wf-recorder' "$STUBLOG")"
has "fallback: hardware H.264 first" "--codec=h264_vaapi --codec-param=qp=22" "$(grep '^wf-recorder' "$STUBLOG" | head -1)"
has "fallback: ends on libx264" "--codec=libx264" "$(grep '^wf-recorder' "$STUBLOG" | tail -1)"
has "fallback: aac when the encoder list is unknown" "--audio-codec=aac" "$(grep '^wf-recorder' "$STUBLOG" | tail -1)"
has "settings.json folder (~ expanded)" "$HOME/Clips/Recording_" "$(sed -n 2p "$PIDFILE")"
"$RECORD" >/dev/null
check "fallback: stops cleanly" "no" "$([[ -e "$PIDFILE" ]] && echo yes || echo no)"

reset
MONO_SLATE_RECORD_CODEC=libvpx-vp9 "$RECORD"
has "MONO_SLATE_RECORD_CODEC forces one encoder" "--codec=libvpx-vp9 --pixel-format=yuv420p" "$(grep '^wf-recorder' "$STUBLOG")"
"$RECORD" >/dev/null

reset
WF_FAIL=libx264 MONO_SLATE_RECORD_CODEC=libx264 "$RECORD"
check "no encoder works: exit 1" "1" "$?"
has "no encoder works: says so" "Recording failed" "$(log)"
check "no encoder works: no state left" "no" "$([[ -e "$PIDFILE" ]] && echo yes || echo no)"

# A PID file naming some other process: never signalled.
sleep 30 &
other=$!
printf '%s\n%s\n' "$other" "$T/x.mp4" >"$PIDFILE"
reset
"$RECORD"
check "foreign PID: exit 1" "1" "$?"
check "foreign PID: left alone" "alive" "$(state "$other")"
has "foreign PID: says so" "Recording state mismatch" "$(log)"
kill "$other" 2>/dev/null
# A stale PID file (process gone) is cleared and a new recording starts.
printf '%s\n%s\n' 999999 "$T/x.mp4" >"$PIDFILE"
reset
"$RECORD"
check "stale PID file: starts anew" "Recording started" "$(log | grep -o 'Recording started')"
"$RECORD" >/dev/null

stub_rm() { rm -f "$T/stub/$1"; }
stub_rm wf-recorder
reset
"$RECORD"
check "no wf-recorder: exit 1" "1" "$?"
has "no wf-recorder: says so" "wf-recorder isn't installed" "$(log)"

exit $fail
