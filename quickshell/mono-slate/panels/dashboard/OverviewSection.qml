import QtQuick
import qs.core
import qs.components
import qs.services

// First view: quick toggles, the four headline readouts, network, storage,
// output volume and now playing. Each card links to its detailed section.
Column {
    id: root

    spacing: Theme.space.m

    function pct(v) { return Math.round(v * 100).toString(); }
    function gib(bytes) { return (bytes / 1073741824).toFixed(1); }

    // ── Quick toggles ──────────────────────────────────────────────────────
    Grid {
        width: parent.width
        columns: 2
        spacing: Theme.space.m
        readonly property real cell: (width - spacing) / 2

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: "\uf0f4"
            label: "Caffeine"
            checked: Caffeine.active
            busy: Caffeine.busy
            available: Caffeine.available
            detail: !Caffeine.available ? "UNAVAILABLE" : checked ? "AWAKE" : "OFF"
            onToggled: Caffeine.toggle()
        }

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: "\uf186"
            label: "Night light"
            checked: Display.nightLight
            detail: Display.error !== "" ? "ERROR" : checked ? Display.temperature + " K" : "OFF"
            onToggled: Display.setNightLight(!Display.nightLight)
        }

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: Audio.muted ? "\uf026" : "\uf028"
            label: "Sound"
            checked: !Audio.muted
            available: Audio.ready
            detail: Audio.muted ? "MUTED" : root.pct(Audio.volume) + "%"
            onToggled: Audio.toggleMute()
        }

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: Audio.sourceMuted ? "\uf131" : "\uf130"
            label: "Microphone"
            checked: !Audio.sourceMuted
            available: Audio.source !== null
            detail: Audio.sourceMuted ? "MUTED" : "LIVE"
            onToggled: Audio.toggleSourceMute()
        }
    }

    // ── Headline readouts ──────────────────────────────────────────────────
    Grid {
        width: parent.width
        columns: 2
        spacing: Theme.space.m
        readonly property real cell: (width - spacing) / 2

        StatTile {
            width: parent.cell
            label: "CPU"
            figure: root.pct(SystemStats.cpuUsage)
            unit: "%"
            detail: isNaN(Sensors.cpuTemp) ? "" : Sensors.cpuTemp.toFixed(0) + "°C"
            history: SystemStats.cpuHistory
            alert: SystemStats.cpuUsage >= 0.9
        }

        StatTile {
            width: parent.cell
            label: "GPU"
            figure: SystemStats.gpuAvailable ? root.pct(SystemStats.gpuUsage) : "—"
            unit: SystemStats.gpuAvailable ? "%" : ""
            detail: isNaN(Sensors.gpuJunction) ? (isNaN(Sensors.gpuEdge) ? "" : Sensors.gpuEdge.toFixed(0) + "°C")
                                                : Sensors.gpuJunction.toFixed(0) + "°C"
            history: SystemStats.gpuHistory
            alert: SystemStats.gpuUsage >= 0.95
        }

        StatTile {
            width: parent.cell
            label: "RAM"
            figure: (SystemStats.memUsed / 1048576).toFixed(1)
            unit: "/ " + (SystemStats.memTotal / 1048576).toFixed(0) + "G"
            detail: root.pct(SystemStats.memUsage) + "%"
            history: SystemStats.memHistory
            alert: SystemStats.memUsage >= 0.9
        }

        StatTile {
            width: parent.cell
            label: "VRAM"
            figure: SystemStats.gpuAvailable ? root.gib(SystemStats.vramUsed) : "—"
            unit: SystemStats.gpuAvailable ? "/ " + Math.round(SystemStats.vramTotal / 1073741824) + "G" : ""
            detail: SystemStats.gpuAvailable ? root.pct(SystemStats.vramUsage) + "%" : ""
            history: []
        }
    }

    // ── Network ────────────────────────────────────────────────────────────
    Card {
        width: parent.width
        title: "NETWORK"
        trailing: NetworkStatus.label.toUpperCase()

        Row {
            spacing: Theme.space.xl
            Txt { text: "\u2193 " + NetStats.formatRate(NetStats.rxRate); font.pixelSize: Theme.size.small }
            Txt { text: "\u2191 " + NetStats.formatRate(NetStats.txRate); font.pixelSize: Theme.size.small; color: Theme.color.textSecondary }
        }

        Graph {
            width: parent.width
            height: 32
            values: NetStats.rxHistory
            maximum: 0
            capacity: SystemStats.historyLength
            lineColor: Theme.color.textSecondary
            dotted: true
        }
    }

    // ── Storage ────────────────────────────────────────────────────────────
    Card {
        width: parent.width
        visible: Storage.rootMount !== null
        title: "STORAGE  /"
        trailing: Storage.rootMount ? Storage.format(Storage.rootMount.avail) + " FREE" : ""

        UsageBar {
            width: parent.width
            value: Storage.rootMount ? Storage.rootMount.used / Storage.rootMount.size : 0
        }
    }

    // ── Output volume ──────────────────────────────────────────────────────
    Card {
        width: parent.width
        visible: Audio.ready
        title: "OUTPUT"
        trailing: Audio.nodeName(Audio.sink).toUpperCase()

        Slider {
            width: parent.width
            value: Audio.volume
            interactive: !Audio.muted
            onMoved: v => Audio.setVolume(v)
        }
    }

    MediaCard {
        width: parent.width
        compact: true
        visible: Media.available
    }

}
