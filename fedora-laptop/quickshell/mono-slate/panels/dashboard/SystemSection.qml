import QtQuick
import qs.core
import qs.components
import qs.services

// Detailed telemetry. Rows for sensors this machine doesn't expose are hidden.
Column {
    id: root

    spacing: Theme.space.m

    function pct(v) { return Math.round(v * 100) + "%"; }
    function temp(v) { return isNaN(v) ? "" : v.toFixed(0) + "°C"; }
    function mhz(v) { return isNaN(v) ? "" : v >= 1000 ? (v / 1000).toFixed(2) + " GHz" : v.toFixed(0) + " MHz"; }
    function gib(bytes) { return (bytes / 1073741824).toFixed(1) + "G"; }
    function kib(k) { return SystemStats.formatKib(k); }

    // ── CPU ────────────────────────────────────────────────────────────────
    Card {
        width: parent.width
        title: "CPU"
        trailing: root.pct(SystemStats.cpuUsage)

        // Per-core bars, one column per logical CPU.
        Row {
            id: cores
            width: parent.width
            height: 36
            spacing: 2
            readonly property int n: Math.max(1, SystemStats.cpuCores.length)

            Repeater {
                model: SystemStats.cpuCores

                Item {
                    required property real modelData
                    width: (cores.width - cores.spacing * (cores.n - 1)) / cores.n
                    height: cores.height

                    Rectangle { anchors.fill: parent; radius: 1; color: Theme.color.subtle }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: Math.max(1, parent.height * modelData)
                        radius: 1
                        color: modelData >= 0.9 ? Theme.color.accent : Theme.color.textSecondary
                        Behavior on height { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }

        KeyValue { label: "TEMPERATURE"; visible: value !== ""; value: root.temp(Sensors.cpuTemp)
                   valueColor: Sensors.cpuTemp >= 85 ? Theme.color.warning : Theme.color.text }
        KeyValue { label: "FREQUENCY AVG / MAX"; visible: !isNaN(Sensors.cpuFreqAvg)
                   value: root.mhz(Sensors.cpuFreqAvg) + " / " + root.mhz(Sensors.cpuFreqMax) }
        KeyValue { label: "LOAD 1 / 5 / 15"; value: SystemInfo.load.map(v => v.toFixed(2)).join("  ") }
    }

    // ── GPU ────────────────────────────────────────────────────────────────
    Card {
        width: parent.width
        visible: SystemStats.gpuAvailable
        title: "GPU"
        trailing: root.pct(SystemStats.gpuUsage)

        Graph {
            width: parent.width
            height: 32
            values: SystemStats.gpuHistory
            capacity: SystemStats.historyLength
            lineColor: Theme.color.textSecondary
            fillOpacity: 0.1
        }

        KeyValue { label: "VRAM"; value: root.gib(SystemStats.vramUsed) + " / " + root.gib(SystemStats.vramTotal) }
        KeyValue { label: "EDGE"; visible: value !== ""; value: root.temp(Sensors.gpuEdge) }
        KeyValue { label: "JUNCTION"; visible: value !== ""; value: root.temp(Sensors.gpuJunction)
                   valueColor: Sensors.gpuJunction >= 95 ? Theme.color.warning : Theme.color.text }
        KeyValue { label: "MEMORY"; visible: value !== ""; value: root.temp(Sensors.gpuMem) }
        KeyValue { label: "POWER"; visible: !isNaN(Sensors.gpuPower)
                   value: Sensors.gpuPower.toFixed(0) + " W" + (isNaN(Sensors.gpuPowerCap) ? "" : " / " + Sensors.gpuPowerCap.toFixed(0) + " W") }
        KeyValue { label: "FAN"; visible: !isNaN(Sensors.gpuFan)
                   value: Sensors.gpuFan === 0 ? "Stopped (zero RPM)" : Sensors.gpuFan.toFixed(0) + " RPM" }
        KeyValue { label: "CORE / MEM CLOCK"; visible: !isNaN(Sensors.gpuSclk)
                   value: root.mhz(Sensors.gpuSclk) + (isNaN(Sensors.gpuMclk) ? "" : " / " + root.mhz(Sensors.gpuMclk)) }
    }

    // ── Memory ─────────────────────────────────────────────────────────────
    Card {
        width: parent.width
        title: "MEMORY"
        trailing: root.pct(SystemStats.memUsage)

        UsageBar { width: parent.width; value: SystemStats.memUsage }
        KeyValue { label: "USED / TOTAL"; value: root.kib(SystemStats.memUsed) + " / " + root.kib(SystemStats.memTotal) }
        KeyValue { label: "AVAILABLE"; value: root.kib(SystemStats.memAvailable) }
        KeyValue { label: "SWAP"; visible: SystemStats.swapTotal > 0
                   value: root.kib(SystemStats.swapTotal - SystemStats.swapFree) + " / " + root.kib(SystemStats.swapTotal) }
        KeyValue { label: "ZRAM"; visible: SystemInfo.zramAvailable
                   value: SystemInfo.zramOrig > 0
                          ? Storage.format(SystemInfo.zramOrig) + " → " + Storage.format(SystemInfo.zramUsed)
                            + "  ×" + SystemInfo.zramRatio.toFixed(1)
                          : "Empty" }
        KeyValue { label: "ZRAM ALGORITHM"; visible: SystemInfo.zramAvailable && value !== ""; value: SystemInfo.zramAlgorithm }
    }

    // ── Storage ────────────────────────────────────────────────────────────
    Card {
        width: parent.width
        visible: Storage.mounts.length > 0
        title: "STORAGE"
        trailing: isNaN(Sensors.nvmeTemp) ? "" : "NVME " + root.temp(Sensors.nvmeTemp)

        Repeater {
            model: Storage.mounts

            Column {
                required property var modelData
                width: parent.width
                spacing: 4

                KeyValue {
                    label: parent.modelData.mount.toUpperCase() + "  " + parent.modelData.fstype
                    value: Storage.format(parent.modelData.used) + " / " + Storage.format(parent.modelData.size)
                }
                UsageBar { width: parent.width; height: 6; value: parent.modelData.used / parent.modelData.size }
            }
        }
    }

    // ── System ─────────────────────────────────────────────────────────────
    Card {
        width: parent.width
        title: "SYSTEM"

        KeyValue { label: "DISTRIBUTION"; value: SystemInfo.distro }
        KeyValue { label: "KERNEL"; value: SystemInfo.kernel }
        KeyValue { label: "HOST"; value: SystemInfo.hostname }
        KeyValue { label: "UPTIME"; value: SystemInfo.formatUptime(SystemInfo.uptime) }
    }
}
