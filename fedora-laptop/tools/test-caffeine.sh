#!/usr/bin/env bash
# Tests bin/mono-slate-caffeine with systemd-inhibit replaced by a stub that
# records its options and runs the command it is given.
set -uo pipefail
# The scripts keep this PATH (stubs first) instead of putting /usr/bin first.
export MONO_SLATE_KEEP_PATH=1
cd "$(dirname "$0")/.." || exit 1
BIN="$PWD/bin/mono-slate-caffeine"
T="$(mktemp -d)"
trap '"$BIN" off >/dev/null 2>&1; rm -rf "$T"' EXIT
export XDG_RUNTIME_DIR="$T"
fail=0

check() {
    if [[ "$2" == "$3" ]]; then echo "  ok    $1"; else echo "  FAIL  $1: expected '$2', got '$3'"; fail=1; fi
}

mkdir -p "$T/stub"
cat >"$T/stub/systemd-inhibit" <<'STUB'
#!/usr/bin/env bash
opts=()
while [[ "${1:-}" == --* ]]; do opts+=("$1"); shift; done
echo "${opts[*]}" >"$XDG_RUNTIME_DIR/inhibit-opts"
"$@"
STUB
chmod +x "$T/stub/systemd-inhibit"
# sleep that takes whole seconds only, as some do: the scripts must not
# need fractions or "infinity".
REAL_SLEEP="$(type -P sleep)"; export REAL_SLEEP
mkdir -p "$T/stub"
printf '#!%s\n%s\n' "$(type -P bash)" 'case "$1" in '\'''\''|*[!0-9]*) echo "sleep: strtonum $1: invalid" >&2; exit 1 ;; esac
exec "$REAL_SLEEP" "$1"' >"$T/stub/sleep"
chmod +x "$T/stub/sleep"
export PATH="$T/stub:$PATH"

echo "mono-slate-caffeine"
check "off at first" "sleepy" "$("$BIN" status | python3 -c 'import json,sys; print(json.load(sys.stdin)["class"])')"
"$BIN" toggle
check "toggle on" "awake" "$("$BIN" status | python3 -c 'import json,sys; print(json.load(sys.stdin)["class"])')"
check "idle and sleep, blocking" "--what=idle:sleep --who=MONO SLATE --why=Caffeine --mode=block" "$(cat "$T/inhibit-opts")"
pid="$(cat "$T/mono-slate-caffeine.pid")"
check "holder alive" "0" "$(kill -0 "$pid" 2>/dev/null; echo $?)"
"$BIN" on
check "on twice keeps one holder" "$pid" "$(cat "$T/mono-slate-caffeine.pid")"
"$BIN" toggle
"$REAL_SLEEP" 0.1
check "toggle off" "sleepy" "$("$BIN" status | python3 -c 'import json,sys; print(json.load(sys.stdin)["class"])')"
check "holder gone" "1" "$(kill -0 "$pid" 2>/dev/null; echo $?)"
check "pid file gone" "no" "$([[ -e "$T/mono-slate-caffeine.pid" ]] && echo yes || echo no)"
# A stale PID file (holder killed elsewhere) reads as off.
echo 999999 >"$T/mono-slate-caffeine.pid"
check "stale pid file is off" "sleepy" "$("$BIN" status | python3 -c 'import json,sys; print(json.load(sys.stdin)["class"])')"
"$BIN" off
exit $fail
