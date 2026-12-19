import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services

// Overview header row: avatar (~/.face, or a dot-matrix initial), greeting,
// display name, uptime and distro.
Item {
    id: root

    implicitHeight: 44

    SystemClock { id: clock; precision: SystemClock.Hours }

    // Pick up a new or removed ~/.face whenever the dashboard opens.
    Component.onCompleted: User.refreshAvatar()
    Connections {
        target: ShellState
        function onDashboardOpenChanged() { if (ShellState.dashboardOpen) User.refreshAvatar(); }
    }

    Rectangle {
        id: frame
        width: 44
        height: 44
        radius: Theme.radiusSmall
        color: Theme.color.elevated
        border.width: Theme.hairline
        border.color: Theme.color.border
        clip: true

        // Fallback: the initial in Doto over a faint dot grid.
        Grid {
            anchors.centerIn: parent
            visible: avatar.status !== Image.Ready
            columns: 7
            spacing: 3
            Repeater {
                model: 49
                Rectangle { width: 2; height: 2; color: Theme.color.subtle }
            }
        }
        Txt {
            anchors.centerIn: parent
            visible: avatar.status !== Image.Ready
            role: "display"
            text: User.initial
            font.pixelSize: 26
            font.weight: Font.Bold
        }

        Image {
            id: avatar
            anchors.fill: parent
            anchors.margins: Theme.hairline
            source: User.avatar
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(88, 88)
            asynchronous: true
            cache: false              // pick up a changed ~/.face on next open
        }
    }

    Column {
        anchors { left: frame.right; leftMargin: Theme.space.l; right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: 2

        Txt {
            text: User.greeting(clock.date).toUpperCase()
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.4
        }
        Txt {
            width: parent.width
            role: "sans"
            text: User.displayName
            font.pixelSize: Theme.size.title
            font.weight: Font.Medium
        }
    }

    Txt {
        anchors { right: parent.right; bottom: parent.bottom }
        // "Fedora Linux 45 (Workstation Edition)" → "FEDORA 45"
        text: SystemInfo.distro.replace(" Linux", "").replace(/\s*\(.*\)\s*$/, "").toUpperCase()
        color: Theme.color.textMuted
        font.pixelSize: Theme.size.tiny
        font.letterSpacing: 1.2
    }
}
