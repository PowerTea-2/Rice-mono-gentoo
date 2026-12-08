import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Output and input: level, mute, and device selection (WirePlumber default).
Column {
    id: root

    spacing: Theme.space.m

    DeviceCard {
        title: "OUTPUT"
        node: Audio.sink
        devices: Audio.sinks
        volume: Audio.volume
        muted: Audio.muted
        glyph: Icons.volume(Audio.volume, Audio.muted)
        onSetVolume: v => Audio.setVolume(v)
        onToggleMute: Audio.toggleMute()
        onSelect: n => Audio.setDefaultSink(n)
    }

    DeviceCard {
        title: "INPUT"
        node: Audio.source
        devices: Audio.sources
        volume: Audio.sourceVolume
        muted: Audio.sourceMuted
        glyph: Icons.micState(Audio.sourceMuted)
        onSetVolume: v => Audio.setSourceVolume(v)
        onToggleMute: Audio.toggleSourceMute()
        onSelect: n => Audio.setDefaultSource(n)
    }

    // Per-application volume, only while something is playing audio.
    Card {
        width: parent.width
        visible: Audio.streams.length > 0
        title: "APPLICATIONS"
        trailing: Audio.streams.length + (Audio.streams.length === 1 ? " STREAM" : " STREAMS")

        Repeater {
            model: Audio.streams

            Column {
                id: app
                required property var modelData
                readonly property bool bound: modelData.ready && modelData.audio
                readonly property bool muted: bound && modelData.audio.muted
                readonly property real volume: bound ? modelData.audio.volume : 0
                width: parent.width
                spacing: 2

                Item {
                    width: parent.width
                    height: name.implicitHeight
                    Txt {
                        id: name
                        width: parent.width - pct.implicitWidth - Theme.space.m
                        role: "sans"
                        text: Audio.streamName(app.modelData) + (Audio.streamDetail(app.modelData) !== "" ? "  ·  " + Audio.streamDetail(app.modelData) : "")
                        elide: Text.ElideRight
                        font.pixelSize: Theme.size.body
                        color: app.muted ? Theme.color.textMuted : Theme.color.text
                    }
                    Txt {
                        id: pct
                        anchors.right: parent.right
                        text: app.muted ? "MUTED" : Math.round(app.volume * 100) + "%"
                        color: Theme.color.textSecondary
                        font.pixelSize: Theme.size.tiny
                    }
                }

                Row {
                    width: parent.width
                    spacing: Theme.space.m
                    Chip {
                        anchors.verticalCenter: parent.verticalCenter
                        implicitHeight: 24
                        highlighted: app.muted
                        onClicked: Audio.toggleStreamMute(app.modelData)
                        Glyph { text: Icons.volume(app.volume, app.muted); color: app.muted ? Theme.color.accent : Theme.color.textSecondary }
                    }
                    Slider {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 40 - Theme.space.m
                        value: app.volume
                        opacity: app.muted ? 0.45 : 1
                        interactive: app.bound
                        onMoved: v => Audio.setStreamVolume(app.modelData, v)
                    }
                }
            }
        }
    }

    Chip {
        anchors.right: parent.right
        implicitHeight: 28
        onClicked: {
            Quickshell.execDetached(Config.bar.audioClickCommand);
            ShellState.closeOverlay();
        }
        Txt { text: "ADVANCED MIXER ↗"; color: Theme.color.textSecondary; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.2 }
    }

    component DeviceCard: Card {
        id: card

        property var node
        property var devices: []
        property real volume
        property bool muted
        property string glyph
        signal setVolume(real v)
        signal toggleMute()
        signal select(var n)

        width: parent ? parent.width : 0
        trailing: card.muted ? "MUTED" : Math.round(card.volume * 100) + "%"

        Row {
            width: parent.width
            spacing: Theme.space.m

            Chip {
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: 28
                highlighted: card.muted
                onClicked: card.toggleMute()
                Glyph { text: card.glyph; color: card.muted ? Theme.color.accent : Theme.color.text }
            }

            Slider {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 40 - Theme.space.m
                value: card.volume
                interactive: card.node !== null
                onMoved: v => card.setVolume(v)
            }
        }

        // Device list: radio-style, current default highlighted.
        Repeater {
            model: card.devices

            Rectangle {
                id: row
                required property var modelData
                readonly property bool current: modelData === card.node

                width: parent.width
                height: 30
                radius: Theme.radiusSmall
                color: rowMouse.containsMouse && !current ? Theme.color.subtle : "transparent"

                Rectangle {
                    id: dot
                    anchors { left: parent.left; leftMargin: Theme.space.s; verticalCenter: parent.verticalCenter }
                    width: 6; height: 6; radius: 1
                    color: row.current ? Theme.color.text : "transparent"
                    border.width: row.current ? 0 : 1
                    border.color: Theme.color.textMuted
                }

                Txt {
                    anchors { left: dot.right; leftMargin: Theme.space.m; right: parent.right; rightMargin: Theme.space.s; verticalCenter: parent.verticalCenter }
                    role: "sans"
                    text: row.modelData.description || row.modelData.nickname || row.modelData.name
                    color: row.current ? Theme.color.text : Theme.color.textSecondary
                    font.pixelSize: Theme.size.body
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: row.current ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: if (!row.current) card.select(row.modelData)
                }
            }
        }
    }
}
