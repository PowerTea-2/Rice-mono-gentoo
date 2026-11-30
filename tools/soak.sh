#!/usr/bin/env bash
# MONO SLATE — soak test: sample the running shell's memory and CPU.
#
#   tools/soak.sh [minutes=30] [interval-seconds=10]
#
# Writes ~/.local/state/mono-slate/soak-<timestamp>.csv and prints a summary:
# RSS at start/end/peak, growth per hour, average and peak CPU. Use the
# desktop normally meanwhile (open the dashboard, play music, get
# notifications), since steady growth while idle is what indicates a leak.
set -Eeuo pipefail

MINUTES="${1:-30}"
INTERVAL="${2:-10}"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/mono-slate"
OUT="$STATE/soak-$(date +%Y%m%d-%H%M%S).csv"
mkdir -p "$STATE"

pid="$(qs list -c mono-slate -j 2>/dev/null | sed -n 's/.*"pid": *\([0-9]*\).*/\1/p' | head -1)"
[[ -n "$pid" ]] || { echo "MONO SLATE isn't running" >&2; exit 1; }

hz="$(getconf CLK_TCK)"
ticks() { awk '{print $14 + $15}' "/proc/$1/stat"; }   # utime + stime

echo "time_s,rss_kib,cpu_pct,threads" > "$OUT"
echo "Sampling pid $pid every ${INTERVAL}s for ${MINUTES} min -> $OUT"

end=$(( $(date +%s) + MINUTES * 60 ))
t0=$(date +%s)
prev_t=$(ticks "$pid"); prev_w=$(date +%s%N)
while (( $(date +%s) < end )); do
    sleep "$INTERVAL"
    [[ -r "/proc/$pid/status" ]] || { echo "process exited" >&2; break; }
    now_t=$(ticks "$pid"); now_w=$(date +%s%N)
    rss=$(awk '/^VmRSS:/ {print $2}' "/proc/$pid/status")
    thr=$(awk '/^Threads:/ {print $2}' "/proc/$pid/status")
    cpu=$(awk -v dt="$((now_t - prev_t))" -v dw="$((now_w - prev_w))" -v hz="$hz" \
          'BEGIN { printf "%.2f", (dt / hz) / (dw / 1e9) * 100 }')
    echo "$(( $(date +%s) - t0 )),$rss,$cpu,$thr" >> "$OUT"
    prev_t=$now_t; prev_w=$now_w
done

awk -F, 'NR > 1 {
    n++; if (n == 1) first = $2; last = $2; t = $1
    if ($2 > peak) peak = $2
    cpu += $3; if ($3 > cpupeak) cpupeak = $3
} END {
    if (n < 2) { print "not enough samples"; exit }
    growth = (last - first) / (t / 3600)
    printf "samples      %d over %d min\n", n, t / 60
    printf "rss          start %.1f MiB, end %.1f MiB, peak %.1f MiB\n", first/1024, last/1024, peak/1024
    printf "rss growth   %+.2f MiB/hour\n", growth / 1024
    printf "cpu          avg %.2f%%, peak %.2f%% (of one core)\n", cpu / n, cpupeak
}' "$OUT"
