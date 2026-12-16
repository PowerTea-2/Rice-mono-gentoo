import QtQuick
import org.kde.kirigami as Kirigami
import "../components"

// One action of the logout screen, as in the Quickshell session menu: a
// square tile with its key letter top right, a glyph and a label. Selected
// tiles are inverted (light, dark ink); an armed one turns red and asks to
// CONFIRM. Without Symbols Nerd Font the glyph falls back to the icon theme.
Rectangle {
    id: tile

    // {id, label, glyph, icon, key}
    required property var action
    property bool selected: false
    property bool armed: false
    property bool glyphFont: true
    // Entrance, 0..1: fades in and rises into place.
    property real reveal: 1

    signal hovered()
    signal clicked()

    readonly property Tokens tk: Tokens {}
    // White on the red confirm state reads better than dark ink.
    readonly property color ink: selected && !armed ? tk.background : tk.text

    width: 124
    height: 124
    radius: tk.radius
    color: armed ? tk.accent
         : selected ? tk.text
         : area.containsMouse ? tk.subtle : tk.elevated
    border.width: 1
    border.color: selected || armed ? "transparent" : tk.border
    opacity: reveal
    transform: Translate { y: (1 - tile.reveal) * 18 }

    Accessible.role: Accessible.Button
    Accessible.name: action.label
    Accessible.onPressAction: tile.clicked()

    Behavior on color { ColorAnimation { duration: tile.tk.animHover; easing.type: Easing.OutCubic } }

    Text {
        anchors { top: parent.top; right: parent.right; margins: tile.tk.spaceM }
        text: tile.action.key
        color: tile.armed ? Qt.alpha(tile.tk.text, 0.7)
             : tile.selected ? Qt.alpha(tile.tk.background, 0.55) : tile.tk.textMuted
        font.family: tile.tk.mono
        font.pixelSize: tile.tk.tiny
        font.letterSpacing: 1.0
        renderType: Text.NativeRendering
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 32 }
        visible: tile.glyphFont
        text: tile.action.glyph
        color: tile.ink
        font.family: tile.tk.icons
        font.pixelSize: 28
        renderType: Text.NativeRendering
    }
    Kirigami.Icon {
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 30 }
        visible: !tile.glyphFont
        width: 32
        height: 32
        source: tile.action.icon
        isMask: true
        color: tile.ink
    }

    Text {
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 20 }
        width: parent.width - 2 * tile.tk.spaceM
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: tile.armed ? "CONFIRM" : tile.action.label
        color: tile.ink
        font.family: tile.armed ? tile.tk.mono : tile.tk.sans
        font.pixelSize: tile.armed ? tile.tk.small : tile.tk.label
        font.weight: Font.Medium
        font.letterSpacing: tile.armed ? 1.6 : 0
        renderType: Text.NativeRendering
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: tile.hovered()
        onClicked: tile.clicked()
    }
}
