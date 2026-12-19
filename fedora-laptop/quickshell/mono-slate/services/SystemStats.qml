pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// CPU / memory / GPU telemetry read directly from procfs and sysfs through
// FileView (async reads, no subprocess per sample).
//
// Polling is adaptive: fast intervals only while something on screen shows
// the numbers (`fast`), otherwise the idle interval.
Singleton {
    id: root

    // True while a visible consumer needs per-second values.
    readonly property bool fast: (Config.bar.showCpu || Config.bar.showRam || Config.bar.showGpu)
                                 || ShellState.overlay === "dashboard"

    // Samples kept for graphs (oldest first), shared by every consumer.
    readonly property int historyLength: Math.max(10, Math.min(300, Config.telemetry.history))

    // ── CPU ────────────────────────────────────────────────────────────────
    property real cpuUsage: 0          // 0..1
    property var cpuCores: []          // per logical CPU, 0..1
    property var cpuHistory: []
    property var _cpuPrev: ({})        // "cpu" | "cpuN" -> { idle, total }

    // ── Memory ─────────────────────────────────────────────────────────────
    property real memTotal: 0          // KiB
    property real memAvailable: 0      // KiB
    readonly property real memUsed: Math.max(0, memTotal - memAvailable)
    readonly property real memUsage: memTotal > 0 ? memUsed / memTotal : 0
    property var memHistory: []
    property real swapTotal: 0
    property real swapFree: 0

    // ── GPU (amdgpu sysfs, discovered at startup) ──────────────────────────
    property string gpuDevice: ""      // e.g. /sys/class/drm/card1/device
    readonly property bool gpuAvailable: gpuDevice !== ""
    property real gpuUsage: 0          // 0..1
    property real vramUsed: 0          // bytes
    property real vramTotal: 0         // bytes
    readonly property real vramUsage: vramTotal > 0 ? vramUsed / vramTotal : 0
    property var gpuHistory: []

    // Diagnostics: last sample time per source (ms since epoch).
    property double lastCpuSample: 0
    property double lastMemSample: 0
    property double lastGpuSample: 0

    // Returns a new array (so bindings see the change) capped at historyLength.
    function pushed(list, value) {
        const out = list.length >= historyLength ? list.slice(list.length - historyLength + 1) : list.slice();
        out.push(value);
        return out;
    }

    function formatKib(kib) {
        const gib = kib / 1048576;
        return gib >= 10 ? gib.toFixed(0) + "G" : gib.toFixed(1) + "G";
    }

    // ── CPU ────────────────────────────────────────────────────────────────
    FileView {
        id: procStat

        path: "/proc/stat"
        printErrors: false
        onLoaded: {
            // Lines: "cpu  user nice system idle iowait irq softirq steal ..."
            //        "cpu0 ...", "cpu1 ...", then non-cpu lines.
            const prev = root._cpuPrev;
            const next = {};
            const cores = [];
            let total = -1;
            for (const line of text().split("\n")) {
                if (!line.startsWith("cpu")) break;
                const parts = line.trim().split(/\s+/);
                const f = parts.slice(1, 9).map(Number);
                if (f.length < 8 || f.some(isNaN)) continue;
                const idle = f[3] + f[4];
                const sum = f.reduce((a, b) => a + b, 0);
                const p = prev[parts[0]];
                const usage = p && sum > p.total
                    ? Math.max(0, Math.min(1, 1 - (idle - p.idle) / (sum - p.total))) : 0;
                next[parts[0]] = { idle, total: sum };
                if (parts[0] === "cpu") total = p ? usage : -1;
                else cores.push(usage);
            }
            root._cpuPrev = next;
            if (total >= 0) {
                root.cpuUsage = total;
                root.cpuCores = cores;
                root.cpuHistory = root.pushed(root.cpuHistory, total);
            }
            root.lastCpuSample = Date.now();
        }
    }

    Timer {
        interval: root.fast ? Config.telemetry.cpuInterval : Config.telemetry.idleInterval
        running: true
        repeat: true
        // No triggeredOnStart: setting `path` already starts the first async
        // read, and an immediate reload() would cancel it.
        onTriggered: procStat.reload()
    }

    // ── Memory ─────────────────────────────────────────────────────────────
    FileView {
        id: meminfo

        path: "/proc/meminfo"
        printErrors: false
        onLoaded: {
            const want = { MemTotal: 0, MemAvailable: 0, SwapTotal: 0, SwapFree: 0 };
            let found = 0;
            for (const line of text().split("\n")) {
                const colon = line.indexOf(":");
                const key = line.slice(0, colon);
                if (key in want) {
                    want[key] = parseInt(line.slice(colon + 1));
                    if (++found === 4) break;
                }
            }
            root.memTotal = want.MemTotal;
            root.memAvailable = want.MemAvailable;
            root.swapTotal = want.SwapTotal;
            root.swapFree = want.SwapFree;
            root.memHistory = root.pushed(root.memHistory, root.memUsage);
            root.lastMemSample = Date.now();
        }
    }

    Timer {
        interval: root.fast ? Config.telemetry.memoryInterval : Config.telemetry.idleInterval
        running: true
        repeat: true
        onTriggered: meminfo.reload()
    }

    // ── GPU ────────────────────────────────────────────────────────────────
    // Discover the first DRM card that exposes amdgpu busy/VRAM counters.
    // Runs once; no card index or PCI address is hardcoded.
    Process {
        id: gpuProbe

        running: true
        command: ["sh", "-c",
            "for d in /sys/class/drm/card*/device; do " +
            "[ -r \"$d/gpu_busy_percent\" ] && [ -r \"$d/mem_info_vram_total\" ] && { echo \"$d\"; exit 0; }; " +
            "done; exit 1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const dev = text.trim();
                if (dev !== "") root.gpuDevice = dev;
                else console.info("[mono-slate] no amdgpu sysfs counters found; GPU telemetry disabled");
            }
        }
    }

    FileView {
        id: gpuBusy

        path: root.gpuAvailable ? root.gpuDevice + "/gpu_busy_percent" : ""
        printErrors: false
        onLoaded: {
            const v = parseInt(text());
            if (!isNaN(v)) {
                root.gpuUsage = v / 100;
                root.gpuHistory = root.pushed(root.gpuHistory, root.gpuUsage);
            }
            root.lastGpuSample = Date.now();
        }
    }

    FileView {
        id: vramUsedFile

        path: root.gpuAvailable ? root.gpuDevice + "/mem_info_vram_used" : ""
        printErrors: false
        onLoaded: {
            const v = parseFloat(text());
            if (!isNaN(v)) root.vramUsed = v;
        }
    }

    FileView {
        id: vramTotalFile

        // Constant for the lifetime of the device; read once.
        path: root.gpuAvailable ? root.gpuDevice + "/mem_info_vram_total" : ""
        printErrors: false
        onLoaded: {
            const v = parseFloat(text());
            if (!isNaN(v)) root.vramTotal = v;
        }
    }

    Timer {
        interval: root.fast ? Config.telemetry.gpuInterval : Config.telemetry.idleInterval
        running: root.gpuAvailable
        repeat: true
        onTriggered: {
            gpuBusy.reload();
            vramUsedFile.reload();
        }
    }
}
