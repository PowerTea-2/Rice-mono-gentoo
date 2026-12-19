pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Mounted block-device filesystems via `df`, refreshed while the dashboard is
// open. btrfs subvolumes of one device are collapsed to their shortest mount.
Singleton {
    id: root

    // [{ device, mount, fstype, size, used, avail }] in bytes, "/" first.
    property var mounts: []
    readonly property var rootMount: mounts.length > 0 && mounts[0].mount === "/" ? mounts[0] : null

    function format(bytes) {
        if (!(bytes >= 0)) return "—";
        const units = ["B", "K", "M", "G", "T"];
        let i = 0;
        while (bytes >= 1024 && i < units.length - 1) { bytes /= 1024; i++; }
        return (bytes >= 100 || i === 0 ? bytes.toFixed(0) : bytes.toFixed(1)) + units[i];
    }

    function refresh() { if (!df.running) df.running = true; }

    Process {
        id: df

        command: ["df", "-B1", "--output=source,target,fstype,size,used,avail",
                  "-x", "tmpfs", "-x", "devtmpfs", "-x", "efivarfs", "-x", "squashfs", "-x", "overlay"]
        stdout: StdioCollector {
            onStreamFinished: {
                const byDevice = {};
                for (const line of text.split("\n").slice(1)) {
                    const f = line.trim().split(/\s+/);
                    if (f.length < 6 || !f[0].startsWith("/dev/")) continue;
                    const m = { device: f[0], mount: f[1], fstype: f[2],
                                size: Number(f[3]), used: Number(f[4]), avail: Number(f[5]) };
                    const prev = byDevice[m.device];
                    if (!prev || m.mount.length < prev.mount.length) byDevice[m.device] = m;
                }
                root.mounts = Object.values(byDevice).sort((a, b) =>
                    a.mount === "/" ? -1 : b.mount === "/" ? 1 : a.mount.localeCompare(b.mount));
            }
        }
    }

    Timer {
        interval: Config.telemetry.storageInterval
        running: ShellState.dashboardOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
