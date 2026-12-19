import QtQuick
import qs.core

// Quick-settings tile: glyph + label + state line. Square, not a pill.
// `checked` is owned by the caller; clicking emits `toggled()`.
Rectangle {
    id: root

    property string glyph
    property string label
    property string detail: checked ? "ON" : "OFF"
    property bool checked: false
    property bool busy: false
    property bool available: true

    signal toggled()

    implicitHeight: 52
    implicitWidth: 120
    radius: Theme.radiusSmall
    color: checked ? Theme.color.text
         : mouse.containsMouse ? Theme.color.subtle : Theme.color.elevated
    border.width: activeFocus ? 1 : 0
    border.color: Theme.color.accent
    opacity: available ? (busy ? 0.6 : 1) : 0.35
    activeFocusOnTab: available

    Keys.onReturnPressed: if (available) root.toggled()
    Keys.onSpacePressed: if (available) root.toggled()

    Behavior on color { ColorAnimation { duration: Motion.hover; easing.type: Easing.OutCubic } }

    scale: mouse.pressed ? Motion.pressScale : 1
    Behavior on scale { NumberAnimation { duration: Motion.press; easing.type: Easing.OutCubic } }

    readonly property color ink: checked ? Theme.color.background : Theme.color.text

    Glyph {
        id: icon
        anchors { left: parent.left; leftMargin: Theme.space.l; verticalCenter: parent.verticalCenter }
        text: root.glyph
        color: root.ink
        font.pixelSize: Theme.size.title
    }

    Column {
        anchors {
            left: icon.right; leftMargin: Theme.space.m
            right: parent.right; rightMargin: Theme.space.s
            verticalCenter: parent.verticalCenter
        }
        spacing: 1

        Txt {
            width: parent.width
            role: "sans"
            text: root.label
            color: root.ink
            font.pixelSize: Theme.size.body
            font.weight: Font.Medium
        }

        Txt {
            width: parent.width
            text: root.detail
            color: root.checked ? Theme.alpha(Theme.color.background, 0.7) : Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.0
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: root.available
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
}
