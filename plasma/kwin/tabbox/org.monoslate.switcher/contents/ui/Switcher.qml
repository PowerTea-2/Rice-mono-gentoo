pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin

// The switcher card: a caption row (WINDOWS, n / total), window thumbnails
// in a grid, and under them a strip of dots, one per window, the current one
// a wide light bar, like the bar's desktop dots. The current window gets a
// light outline; minimised ones are dimmed. Click a window to switch to it;
// hover shows a close button.
FocusScope {
    id: root

    required property var model
    property int currentIndex: 0
    property rect screenGeometry: Qt.rect(0, 0, 1920, 1080)

    signal moved(int index)
    signal activated(int index)
    signal closeRequested(int index)

    readonly property Tokens tk: Tokens {}

    readonly property int count: grid.count
    readonly property real screenFactor: screenGeometry.width > 0 && screenGeometry.height > 0
        ? screenGeometry.width / screenGeometry.height : 16 / 9
    readonly property int thumbW: 208
    readonly property int thumbH: Math.round(thumbW / screenFactor)
    readonly property int inset: tk.spaceM
    readonly property int captionH: 26
    readonly property int cellW: thumbW + inset * 2
    readonly property int cellH: thumbH + captionH + inset * 2
    readonly property int maxColumns: Math.max(1, Math.floor(screenGeometry.width * 0.85 / cellW))
    readonly property int maxRows: Math.max(1, Math.floor(screenGeometry.height * 0.6 / cellH))
    readonly property int columns: Math.max(1, Math.min(count, maxColumns))
    readonly property int rows: Math.max(1, Math.min(Math.ceil(count / columns), maxRows))
    readonly property int padding: tk.spaceL

    width: Math.max(columns * cellW, 320) + padding * 2
    height: padding + header.height + tk.spaceM + grid.height + tk.spaceM + dots.height + padding

    // ── Caption ──────────────────────────────────────────────────────────
    Item {
        id: header

        x: root.padding
        y: root.padding
        width: root.width - root.padding * 2
        height: 14

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: i18nd("kwin", "Windows").toUpperCase()
            color: root.tk.textMuted
            font.family: root.tk.mono
            font.pixelSize: root.tk.tiny
            font.letterSpacing: 1.4
            renderType: Text.NativeRendering
        }
        Text {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: root.count > 0
            text: (root.currentIndex + 1) + " / " + root.count
            color: root.tk.textSecondary
            font.family: root.tk.mono
            font.pixelSize: root.tk.tiny
            font.letterSpacing: 0.6
            renderType: Text.NativeRendering
        }
    }

    // ── Windows ──────────────────────────────────────────────────────────
    GridView {
        id: grid

        x: Math.round((root.width - width) / 2)
        y: header.y + header.height + root.tk.spaceM
        width: root.columns * root.cellW
        height: root.rows * root.cellH
        clip: true
        interactive: false
        focus: true

        model: root.model
        currentIndex: root.currentIndex
        cellWidth: root.cellW
        cellHeight: root.cellH
        keyNavigationWraps: true
        highlightMoveDuration: 0

        onCurrentIndexChanged: {
            positionViewAtIndex(currentIndex, GridView.Contain);
            if (currentIndex !== root.currentIndex)
                root.moved(currentIndex);
        }

        delegate: MouseArea {
            id: tile

            required property int index
            required property string caption
            required property var icon
            required property var windowId
            required property bool minimized
            required property bool closeable

            readonly property bool current: GridView.isCurrentItem

            width: root.cellW
            height: root.cellH
            hoverEnabled: true
            Accessible.name: caption
            Accessible.role: Accessible.ListItem
            onClicked: root.activated(index)

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: root.tk.radius
                color: tile.current ? root.tk.elevated
                     : tile.containsMouse ? Qt.alpha(root.tk.text, 0.04) : "transparent"
                border.width: 1
                border.color: tile.current ? root.tk.text
                            : tile.containsMouse ? root.tk.borderStrong : "transparent"
                Behavior on color { ColorAnimation { duration: root.tk.animHover; easing.type: Easing.OutCubic } }
                Behavior on border.color { ColorAnimation { duration: root.tk.animHover; easing.type: Easing.OutCubic } }
            }

            // Thumbnail on the darkest tone, hairline edge.
            Rectangle {
                id: frame

                x: root.inset
                y: root.inset
                width: root.thumbW
                height: root.thumbH
                radius: root.tk.radiusSmall
                color: root.tk.background
                border.width: 1
                border.color: root.tk.border
                opacity: tile.minimized ? 0.5 : 1

                KWin.WindowThumbnail {
                    anchors.fill: parent
                    anchors.margins: 1
                    wId: tile.windowId
                }
            }

            // Close, as on the window frames: red on hover.
            MouseArea {
                id: close

                anchors.top: frame.top
                anchors.right: frame.right
                anchors.margins: root.tk.spaceS
                width: 20
                height: 20
                visible: tile.closeable && (tile.containsMouse || close.containsMouse)
                hoverEnabled: true
                Accessible.name: i18nd("kwin", "Close")
                Accessible.role: Accessible.Button
                onClicked: root.closeRequested(tile.index)

                Rectangle {
                    anchors.fill: parent
                    radius: root.tk.radiusSmall - 1
                    color: close.containsMouse ? root.tk.accent : root.tk.elevated
                    border.width: close.containsMouse ? 0 : 1
                    border.color: root.tk.border
                }
                Text {
                    anchors.centerIn: parent
                    text: "×"
                    color: close.containsMouse ? "#ffffff" : root.tk.text
                    font.family: root.tk.sans
                    font.pixelSize: root.tk.label
                    renderType: Text.NativeRendering
                }
            }

            Row {
                x: root.inset
                y: frame.y + frame.height + root.tk.spaceS + 2
                width: root.thumbW
                spacing: root.tk.spaceS + 2

                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    source: tile.icon
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 22
                    text: tile.caption
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    color: tile.current ? root.tk.text : root.tk.textSecondary
                    font.family: root.tk.sans
                    font.pixelSize: root.tk.body
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    Text {
        anchors.centerIn: grid
        visible: root.count === 0
        text: i18ndc("kwin", "@info:placeholder no entries in the task switcher", "No open windows")
        color: root.tk.textSecondary
        font.family: root.tk.mono
        font.pixelSize: root.tk.small
        renderType: Text.NativeRendering
    }

    // ── Dot strip ────────────────────────────────────────────────────────
    Row {
        id: dots

        anchors.horizontalCenter: parent.horizontalCenter
        y: grid.y + grid.height + root.tk.spaceM
        height: 6
        spacing: 4
        // Past this many it stops reading as dots.
        visible: root.count > 1 && root.count <= 40

        Repeater {
            model: dots.visible ? root.count : 0

            Rectangle {
                required property int index
                readonly property bool current: index === root.currentIndex

                anchors.verticalCenter: parent.verticalCenter
                width: current ? 18 : 6
                height: 6
                radius: 1
                color: current ? root.tk.text : root.tk.textSecondary
                Behavior on width { NumberAnimation { duration: root.tk.animSmall; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: root.tk.animSmall; easing.type: Easing.OutCubic } }
            }
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Left)
            grid.moveCurrentIndexLeft();
        else if (event.key === Qt.Key_Right)
            grid.moveCurrentIndexRight();
        else if (event.key === Qt.Key_Up)
            grid.moveCurrentIndexUp();
        else if (event.key === Qt.Key_Down)
            grid.moveCurrentIndexDown();
        else
            return;
        event.accepted = true;
    }
}
