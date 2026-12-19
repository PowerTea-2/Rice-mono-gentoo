import QtQuick
import qs.core
import qs.components
import qs.services

// First view: quick toggles, the four headline readouts (battery in place of
// VRAM on a laptop), network, storage, output volume, screen brightness and
// now playing. Each card links to its detailed section.
Column {
    id: root

    spacing: Theme.space.m

    function pct(v) { return Math.round(v * 100).toString(); }
    function gib(bytes) { return (bytes / 1073741824).toFixed(1); }

    UserRow { width: parent.width }

    // ── Quick toggles ──────────────────────────────────────────────────────
    Grid {
        width: parent.width
        columns: 2
        spacing: Theme.space.m
        readonly property real cell: (width - spacing) / 2

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: Icons.coffee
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
            glyph: Icons.nightLight
            label: "Night light"
            checked: Display.nightLight
            detail: Display.error !== "" ? "ERROR" : checked ? Display.temperature + " K" : "OFF"
            onToggled: Display.setNightLight(!Display.nightLight)
        }

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: Icons.volume(Audio.volume, Audio.muted)
            label: "Sound"
            checked: !Audio.muted
            available: Audio.ready
            detail: Audio.muted ? "MUTED" : root.pct(Audio.volume) + "%"
            onToggled: Audio.toggleMute()
        }

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: Icons.micState(Audio.sourceMuted)
            label: "Microphone"
            checked: !Audio.sourceMuted
            available: Audio.source !== null
            detail: Audio.sourceMuted ? "MUTED" : "LIVE"
            onToggled: Audio.toggleSourceMute()
        }

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: !BluetoothStatus.enabled ? Icons.bluetoothOff
                 : BluetoothStatus.connected.length > 0 ? Icons.bluetoothConnected : Icons.bluetooth
            label: "Bluetooth"
            checked: BluetoothStatus.enabled
            busy: BluetoothStatus.busy
            available: BluetoothStatus.available && !BluetoothStatus.blocked
            detail: BluetoothStatus.label
            onToggled: BluetoothStatus.toggle()
        }

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: Icons.profileSaver
            label: "Power saver"
            checked: Profiles.saver
            available: Profiles.available
            detail: !Profiles.available ? "NO DAEMON" : Profiles.label(Profiles.current)
            onToggled: Profiles.toggleSaver()
        }

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: Icons.gamepad
            label: "Game mode"
            checked: GameMode.active
            detail: GameMode.error !== "" ? "ERROR" : checked ? "NO EFFECTS" : "OFF"
            onToggled: GameMode.toggle()
        }

        Toggle {
            width: parent.cell
            implicitHeight: 46
            glyph: Notifications.dnd ? Icons.bellOff : Icons.bell
            label: "Do not disturb"
            checked: Notifications.dnd
            available: Notifications.serverActive
            detail: !Notifications.serverActive ? "SWAYNC" : checked ? "ON" : "OFF"
            onToggled: Notifications.toggleDnd()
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

        // Laptops: the battery instead of the APU's VRAM carve-out.
        StatTile {
            width: parent.cell
            visible: Battery.available
            label: "BATTERY"
            figure: Battery.percent.toString()
            unit: "%"
            detail: Battery.timeLabel !== "" ? Battery.timeLabel.toUpperCase() : Battery.stateLabel
            history: Battery.history
            alert: Battery.low
        }

        StatTile {
            width: parent.cell
            visible: !Battery.available
            label: "VRAM"
            figure: SystemStats.gpuAvailable ? root.gib(SystemStats.vramUsed) : "—"
            unit: SystemStats.gpuAvailable ? "/ " + Math.round(SystemStats.vramTotal / 1073741824) + "G" : ""
            detail: SystemStats.gpuAvailable ? root.pct(SystemStats.vramUsage) + "%" : ""
            history: []
        }
    }

    // ── Weather (opt-in) ───────────────────────────────────────────────────
    Card {
        width: parent.width
        visible: Weather.enabled
        title: "WEATHER"
        trailing: Weather.error !== "" ? Weather.error.toUpperCase() : Config.weather.place.split(",")[0].toUpperCase()

        Item {
            width: parent.width
            height: 48

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.space.l

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Weather.glyph(Weather.code, Weather.isDay)
                    font.pixelSize: 26
                    color: Theme.color.textSecondary
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    role: "display"
                    text: isNaN(Weather.temperature) ? "\u2014" : Math.round(Weather.temperature) + "\u00b0"
                    font.pixelSize: 34
                    font.weight: Font.Bold
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Txt { role: "sans"; text: Weather.describe(Weather.code); font.pixelSize: Theme.size.body }
                    Txt {
                        text: isNaN(Weather.feelsLike) ? "" : "FEELS " + Math.round(Weather.feelsLike) + "\u00b0  \u00b7  " + Weather.humidity + "%"
                        color: Theme.color.textMuted
                        font.pixelSize: Theme.size.tiny
                        font.letterSpacing: 1.0
                    }
                }
            }

            // Next three days.
            Row {
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Theme.space.l

                Repeater {
                    model: Weather.daily.slice(1, 4)
                    Column {
                        id: day
                        required property var modelData
                        spacing: 2
                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatDate(new Date(day.modelData.date + "T12:00:00"), "ddd").toUpperCase()
                            color: Theme.color.textMuted
                            font.pixelSize: Theme.size.tiny
                        }
                        Glyph {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Weather.glyph(day.modelData.code, true)
                            color: Theme.color.textSecondary
                            font.pixelSize: Theme.size.body
                        }
                        Txt {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Math.round(day.modelData.max) + "/" + Math.round(day.modelData.min)
                            font.pixelSize: Theme.size.tiny
                        }
                    }
                }
            }
        }
    }

    CalendarCard { width: parent.width }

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

    // ── Screen brightness ──────────────────────────────────────────────────
    Card {
        width: parent.width
        visible: Brightness.available
        title: "BRIGHTNESS"
        trailing: Math.round(Brightness.level * 100) + "%"

        Slider {
            width: parent.width
            step: Brightness.step
            value: Brightness.level
            onMoved: v => Brightness.setLevel(v)
        }
    }

    // Always shown: when nothing plays, Dot sleeps here.
    MediaCard {
        width: parent.width
        compact: true
    }

}
