import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// The island at rest: the bar clock, with live activity tucked in on either
// side — a recording on the left (click stops it), the playing track on the
// right. Items appear and leave instantly in the layout; the island's spring
// does the morphing, the items fade.
Row {
    id: root

    spacing: Theme.space.m

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ── Recording ──────────────────────────────────────────────────────────
    Item {
        id: rec

        anchors.verticalCenter: parent.verticalCenter
        visible: Recording.active
        width: recRow.implicitWidth
        height: recRow.implicitHeight
        onVisibleChanged: if (visible) recIn.restart()
        NumberAnimation on opacity { id: recIn; from: 0; to: 1; duration: Motion.small; easing.type: Easing.OutCubic }

        Row {
            id: recRow
            spacing: Theme.space.s

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 8; height: 8; radius: 4
                color: Theme.color.accent
                // REC blink on the seconds tick.
                opacity: Recording.elapsed % 2 === 0 ? 1 : 0.3
                Behavior on opacity { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
            }

            Txt {
                anchors.verticalCenter: parent.verticalCenter
                text: Recording.format(Recording.elapsed)
                font.pixelSize: Theme.size.small
            }
        }

        MouseArea {
            // A little larger than the pair, so it's easy to hit.
            anchors.fill: parent
            anchors.margins: -Theme.space.s
            cursorShape: Qt.PointingHandCursor
            onClicked: Recording.toggle()
        }
    }

    // ── Clock ──────────────────────────────────────────────────────────────
    Txt {
        anchors.verticalCenter: parent.verticalCenter
        role: "display"
        text: Qt.formatDateTime(clock.date, "HH:mm")
        font.pixelSize: Theme.size.display
        font.weight: Font.Bold
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: Theme.size.body
        color: Theme.color.border
    }

    Txt {
        anchors.verticalCenter: parent.verticalCenter
        text: Qt.formatDateTime(clock.date, "ddd dd MMM").toUpperCase()
        color: Theme.color.textSecondary
        font.pixelSize: Theme.size.small
        font.letterSpacing: 1.0
    }

    // ── Now playing ────────────────────────────────────────────────────────
    Row {
        id: media

        anchors.verticalCenter: parent.verticalCenter
        visible: Media.playing
        spacing: Theme.space.s
        onVisibleChanged: if (visible) mediaIn.restart()
        NumberAnimation on opacity { id: mediaIn; from: 0; to: 1; duration: Motion.small; easing.type: Easing.OutCubic }

        // Spectrum only while cava already runs for something else (it
        // isn't started just for this).
        VisualiserBars {
            anchors.verticalCenter: parent.verticalCenter
            visible: Visualiser.running
            width: 24
            rows: 3
            dot: 2
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 16; height: 16
            radius: Math.min(4, Theme.radiusSmall)
            color: Theme.color.subtle
            clip: true

            Glyph {
                anchors.centerIn: parent
                visible: art.status !== Image.Ready
                text: Icons.play
                color: Theme.color.text
                font.pixelSize: Theme.size.small
            }

            Image {
                id: art
                anchors.fill: parent
                source: Media.player ? Media.player.trackArtUrl : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(32, 32)
                asynchronous: true
            }
        }
    }
}
