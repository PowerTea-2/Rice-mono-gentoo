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
