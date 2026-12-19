import QtQuick
import qs.core

// Interactive bar cell: hover/press surface, keyboard focus ring, and
// click/scroll signals. Content goes in the default property and is laid out
// horizontally.
Item {
    id: root

    default property alias content: row.data
    property alias spacing: row.spacing
    property int padding: Theme.space.m
    property bool interactive: true
    property bool highlighted: false

    readonly property bool hovered: mouse.containsMouse
    readonly property bool pressed: mouse.pressed

    signal clicked()
    signal rightClicked()
    signal middleClicked()
    signal scrolled(int delta)   // +1 up, -1 down

    implicitWidth: row.implicitWidth + padding * 2
    implicitHeight: Theme.barHeight - Theme.space.m

    activeFocusOnTab: interactive

    // Press feedback: a slight sink while held.
    scale: pressed ? Motion.pressScale : 1
    Behavior on scale { NumberAnimation { duration: Motion.press; easing.type: Easing.OutCubic } }
    Keys.onReturnPressed: root.clicked()
    Keys.onSpacePressed: root.clicked()

    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSmall
        color: root.pressed ? Theme.color.subtle
             : root.hovered || root.highlighted ? Theme.color.elevated
             : "transparent"
        border.width: root.activeFocus ? 1 : 0
        border.color: Theme.color.borderStrong

        Behavior on color { ColorAnimation { duration: Motion.hover; easing.type: Easing.OutCubic } }
    }

    Row {
        id: row

        anchors.centerIn: parent
        spacing: Theme.space.s
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        enabled: root.interactive
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor

        onClicked: mouseEvent => {
            if (mouseEvent.button === Qt.RightButton) root.rightClicked();
            else if (mouseEvent.button === Qt.MiddleButton) root.middleClicked();
            else root.clicked();
        }

        // Accumulate high-resolution wheel deltas into whole notches.
        property int _acc: 0
        onWheel: wheel => {
            _acc += wheel.angleDelta.y;
            while (Math.abs(_acc) >= 120) {
                const step = _acc > 0 ? 1 : -1;
                _acc -= step * 120;
                root.scrolled(step);
            }
        }
    }
}
