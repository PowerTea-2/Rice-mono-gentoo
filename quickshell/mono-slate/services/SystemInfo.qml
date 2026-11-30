pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Uptime, load, kernel, distribution and zram statistics.
// Static values are read once; the rest only while the dashboard is open.
Singleton {
    id: root

    // The session menu header shows uptime too.
    readonly property bool active: ShellState.dashboardOpen || ShellState.overlay === "session"

    property real uptime: 0            // seconds
    property var load: [0, 0, 0]
    property string kernel: ""
    property string distro: ""
    property string hostname: ""

    // zram0 (absent → available false).
    property bool zramAvailable: false
    property real zramOrig: 0          // bytes of uncompressed data stored
    property real zramCompr: 0         // bytes after compression
    property real zramUsed: 0          // bytes of RAM actually used
    property real zramSize: 0          // configured disk size
    property string zramAlgorithm: ""
    readonly property real zramRatio: zramCompr > 0 ? zramOrig / zramCompr : 0

    function formatUptime(s) {
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return d > 0 ? `${d}d ${h}h` : h > 0 ? `${h}h ${m}m` : `${m}m`;
    }

    FileView {
        path: "/proc/sys/kernel/osrelease"
        printErrors: false
        onLoaded: root.kernel = text().trim()
    }

    FileView {
        path: "/proc/sys/kernel/hostname"
        printErrors: false
        onLoaded: root.hostname = text().trim()
    }

    FileView {
        path: "/etc/os-release"
        printErrors: false
        onLoaded: {
            const m = text().match(/^PRETTY_NAME=["']?([^"'\n]*)/m);
            root.distro = m ? m[1] : "";
        }
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        printErrors: false
        onLoaded: root.uptime = parseFloat(text()) || 0
    }

    FileView {
        id: loadFile
        path: "/proc/loadavg"
        printErrors: false
        onLoaded: root.load = text().trim().split(/\s+/).slice(0, 3).map(Number)
    }

    // mm_stat: orig_data_size compr_data_size mem_used_total mem_limit ...
    FileView {
        id: zramStat
        path: "/sys/block/zram0/mm_stat"
        printErrors: false
        onLoadFailed: root.zramAvailable = false
        onLoaded: {
            const f = text().trim().split(/\s+/).map(Number);
            if (f.length < 3) return;
            root.zramOrig = f[0];
            root.zramCompr = f[1];
            root.zramUsed = f[2];
            root.zramAvailable = true;
        }
    }

    FileView {
        path: "/sys/block/zram0/disksize"
        printErrors: false
        onLoaded: root.zramSize = Number(text().trim()) || 0
    }

    // e.g. "lzo lzo-rle [zstd] lz4" — the bracketed one is active.
    FileView {
        path: "/sys/block/zram0/comp_algorithm"
        printErrors: false
        onLoaded: {
            const m = text().match(/\[([^\]]+)\]/);
            root.zramAlgorithm = m ? m[1] : text().trim();
        }
    }

    Timer {
        interval: Config.telemetry.sensorInterval
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            uptimeFile.reload();
            loadFile.reload();
            if (root.zramAvailable) zramStat.reload();
        }
    }
}
