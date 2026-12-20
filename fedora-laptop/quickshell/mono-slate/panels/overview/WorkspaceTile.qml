import QtQuick
import qs.core
import qs.components
import "layout.js" as Layout

// A workspace in the overview's strip: the monitor in miniature with its
// windows as outlines, and its number below (a red dot on the one shown).
// Click: show it. Drop a window on it: move the window there. Without a
// workspace it's the "new" tile: the first empty workspace on this monitor.
Item {
    id: tile

    required property var view          // OverviewContent
    property var workspace: null        // HyprlandWorkspace; null: new

    readonly property string target: workspace ? String(workspace.id) : "emptym"
    readonly property bool current: workspace !== null && workspace === view.workspace
    readonly property bool dropping: view.dropHover !== "" && view.dropHover === target
    readonly property string label: {
        if (!workspace) return "NEW";
        const name = String(workspace.name);
        return /^[0-9]+$/.test(name) ? (workspace.id < 10 ? "0" : "") + workspace.id : name.toUpperCase();
    }

    width: view.tileWidth
    height: view.tileHeight + Theme.space.s + caption.implicitHeight

    Rectangle {
        id: miniature

        width: parent.width
        height: tile.view.tileHeight
        radius: Theme.radiusSmall
        color: Theme.color.background
        clip: true
        border.width: tile.dropping ? 2 : Theme.hairline
        border.color: tile.dropping ? Theme.color.accent
                    : tile.current ? Theme.color.textSecondary
                    : area.containsMouse ? Theme.color.borderStrong
                    : Theme.color.border

        Behavior on border.color { ColorAnimation { duration: Motion.hover } }

        // Windows, to scale.
        Repeater {
            model: tile.workspace ? tile.workspace.toplevels.values : []

            delegate: Rectangle {
                required property var modelData
                readonly property var r: Layout.windowRect(modelData.lastIpcObject, tile.view.originX, tile.view.originY)
                readonly property real s: tile.view.width > 0 ? miniature.width / tile.view.width : 0

                visible: r !== null
                x: r ? Math.round(r.x * s) : 0
                y: r ? Math.round(r.y * s) : 0
                width: r ? Math.max(2, Math.round(r.w * s)) : 0
                height: r ? Math.max(2, Math.round(r.h * s)) : 0
                radius: 1
                color: Theme.color.subtle
                border.width: 1
                border.color: tile.current ? Theme.color.borderStrong : Theme.color.border
            }
        }

        Glyph {
            anchors.centerIn: parent
            visible: tile.workspace === null
            text: Icons.plus
            color: area.containsMouse || tile.dropping ? Theme.color.text : Theme.color.textMuted
        }
    }

    Row {
        id: caption

        anchors.top: miniature.bottom
        anchors.topMargin: Theme.space.s
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Theme.space.s

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 4
            height: 4
            radius: 2
            color: Theme.color.accent
            visible: tile.current
        }
        Txt {
            text: tile.label
            color: tile.current ? Theme.color.text : Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.2
        }
    }

    MouseArea {
        id: area

        anchors.fill: parent
        enabled: tile.view.interactive
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: tile.view.showWorkspace(tile.target)
    }
}
