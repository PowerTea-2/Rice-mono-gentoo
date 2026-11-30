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

    // ── CPU ────────────────────────────────────────────────────────────────
    property real cpuUsage: 0          // 0..1
    property var _cpuPrev: null

    // ── Memory ─────────────────────────────────────────────────────────────
    property real memTotal: 0          // KiB
    property real memAvailable: 0      // KiB
    readonly property real memUsed: Math.max(0, memTotal - memAvailable)
    readonly property real memUsage: memTotal > 0 ? memUsed / memTotal : 0
    property real swapTotal: 0
    property real swapFree: 0

    // ── GPU (amdgpu sysfs, discovered at startup) ──────────────────────────
    property string gpuDevice: ""      // e.g. /sys/class/drm/card1/device
    readonly property bool gpuAvailable: gpuDevice !== ""
    property real gpuUsage: 0          // 0..1
    property real vramUsed: 0          // bytes
    property real vramTotal: 0         // bytes
    readonly property real vramUsage: vramTotal > 0 ? vramUsed / vramTotal : 0

    // Diagnostics: last sample time per source (ms since epoch).
    property double lastCpuSample: 0
    property double lastMemSample: 0
    property double lastGpuSample: 0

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
            const line = text().split("\n", 1)[0]; // "cpu  user nice system idle iowait irq softirq steal ..."
            const f = line.trim().split(/\s+/).slice(1, 9).map(Number);
            if (f.length < 8 || f.some(isNaN)) return;
            const idle = f[3] + f[4];
            const total = f.reduce((a, b) => a + b, 0);
            const prev = root._cpuPrev;
            if (prev && total > prev.total) {
                root.cpuUsage = Math.max(0, Math.min(1, 1 - (idle - prev.idle) / (total - prev.total)));
            }
            root._cpuPrev = { idle, total };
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
            if (!isNaN(v)) root.gpuUsage = v / 100;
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
