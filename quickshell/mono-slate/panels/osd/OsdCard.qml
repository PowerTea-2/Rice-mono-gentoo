import QtQuick
import qs.core
import qs.components
import qs.services

// OSD card content; hosted by Osd.qml, previewable offscreen.
Rectangle {
    id: card

    property string kind: "volume"      // "volume" | "mic" | "media" | "caps"
    property real progress: 1

    width: 300
    height: 60
    radius: Theme.radius
    color: Theme.alpha(Theme.color.surface, Math.min(1, Theme.panelOpacity + 0.08))
    border.width: Theme.hairline
    border.color: Theme.color.border
    opacity: card.progress
    transform: Translate { y: (1 - card.progress) * 10 }
    scale: 0.94 + 0.06 * card.progress

    // ── Volume / microphone ────────────────────────────────────────────
    Item {
        anchors.fill: parent
        anchors.margins: Theme.space.l
        visible: card.kind === "volume" || card.kind === "mic"

        readonly property bool mic: card.kind === "mic"
        readonly property bool muted: mic ? Audio.sourceMuted : Audio.muted
        readonly property real level: mic ? Audio.sourceVolume : Audio.volume

        Glyph {
            id: glyph
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: 22
            text: parent.mic ? Icons.micState(parent.muted) : Icons.volume(parent.level, parent.muted)
            color: parent.muted ? Theme.color.accent : Theme.color.text
            font.pixelSize: Theme.size.title
        }

        UsageBar {
            anchors { left: glyph.right; leftMargin: Theme.space.l; right: value.left; rightMargin: Theme.space.l; verticalCenter: parent.verticalCenter }
            segments: 20
            height: 10
            alertAt: 2              // never accent for loudness
            value: parent.muted ? 0 : parent.level
            // Glide between levels instead of jumping a step per key press.
            Behavior on value { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
        }

        Txt {
            id: value
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: 44
            horizontalAlignment: Text.AlignRight
            role: parent.muted ? "mono" : "display"
            text: parent.muted ? "MUTE" : Math.round(parent.level * 100)
            color: parent.muted ? Theme.color.accent : Theme.color.text
            font.pixelSize: parent.muted ? Theme.size.small : Theme.size.title + 4
            font.weight: Font.Bold
        }
    }

    // ── Caps Lock ──────────────────────────────────────────────────────────
    Row {
        anchors.centerIn: parent
        spacing: Theme.space.l
        visible: card.kind === "caps"

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            text: Icons.capsLock
            color: Keyboard.capsLock ? Theme.color.warning : Theme.color.textMuted
            font.pixelSize: Theme.size.title + 4
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            text: Keyboard.capsLock ? "CAPS LOCK ON" : "CAPS LOCK OFF"
            color: Keyboard.capsLock ? Theme.color.text : Theme.color.textSecondary
            font.pixelSize: Theme.size.small
            font.letterSpacing: 1.6
        }
    }

    // ── Track change ───────────────────────────────────────────────────
    Row {
        anchors.fill: parent
        anchors.margins: Theme.space.m
        spacing: Theme.space.l
        visible: card.kind === "media"

        Rectangle {
            width: 44; height: 44
            radius: Theme.radiusSmall
            color: Theme.color.subtle
            clip: true
            Image {
                anchors.fill: parent
                source: Media.player ? Media.player.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(88, 88)
                asynchronous: true
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 44 - parent.spacing
            spacing: 1
            Txt {
                width: parent.width
                text: (Media.playing ? "▶ " : "‖ ") + (Media.player ? Media.player.identity.toUpperCase() : "")
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.2
            }
            Txt { width: parent.width; role: "sans"; text: Media.title(Media.player); font.pixelSize: Theme.size.label; font.weight: Font.Medium }
            Txt { width: parent.width; role: "sans"; text: Media.artist(Media.player); color: Theme.color.textSecondary; font.pixelSize: Theme.size.small; visible: text !== "" }
        }
    }
}
