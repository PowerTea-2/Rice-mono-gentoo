pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Network throughput from /proc/net/dev. Measures the primary connected
// interface (see Network), or the sum of all non-loopback interfaces when
// none is known. Fast while the dashboard is open, idle interval otherwise.
Singleton {
    id: root

    readonly property string iface: NetworkStatus.primary ? NetworkStatus.primary.name : ""
    property real rxRate: 0            // bytes/s
    property real txRate: 0
    property var rxHistory: []
    property var txHistory: []
    property var _prev: null

    function formatRate(bps) {
        if (!(bps >= 0)) return "—";
        if (bps < 1024) return bps.toFixed(0) + " B/s";
        if (bps < 1048576) return (bps / 1024).toFixed(bps < 10240 ? 1 : 0) + " K/s";
        if (bps < 1073741824) return (bps / 1048576).toFixed(bps < 10485760 ? 1 : 0) + " M/s";
        return (bps / 1073741824).toFixed(1) + " G/s";
    }

    FileView {
        id: dev

        path: "/proc/net/dev"
        printErrors: false
        onLoaded: {
            let rx = 0, tx = 0;
            for (const line of text().split("\n")) {
                const colon = line.indexOf(":");
                if (colon < 0) continue;
                const name = line.slice(0, colon).trim();
                if (name === "lo") continue;
                if (root.iface !== "" && name !== root.iface) continue;
                const f = line.slice(colon + 1).trim().split(/\s+/);
                rx += Number(f[0]);
                tx += Number(f[8]);
            }
            const now = Date.now();
            const p = root._prev;
            // Reset on interface change or counter wrap instead of showing a spike.
            if (p && p.iface === root.iface && rx >= p.rx && tx >= p.tx && now > p.t) {
                const dt = (now - p.t) / 1000;
                root.rxRate = (rx - p.rx) / dt;
                root.txRate = (tx - p.tx) / dt;
                root.rxHistory = SystemStats.pushed(root.rxHistory, root.rxRate);
                root.txHistory = SystemStats.pushed(root.txHistory, root.txRate);
            }
            root._prev = { rx, tx, t: now, iface: root.iface };
        }
    }

    Timer {
        interval: ShellState.dashboardOpen ? 1000 : Config.telemetry.idleInterval
        running: true
        repeat: true
        onTriggered: dev.reload()
    }
}
