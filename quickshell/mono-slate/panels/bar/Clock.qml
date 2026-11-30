import QtQuick
import Quickshell
import qs.core
import qs.components

// Centre clock: dot-matrix time with a small mono date.
Chip {
    id: root

    interactive: false
    spacing: Theme.space.m

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Txt {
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
        text: Qt.formatDateTime(clock.date, "ddd dd MMM").toUpperCase()
        color: Theme.color.textSecondary
        font.pixelSize: Theme.size.small
        font.letterSpacing: 1.0
    }
}
