import QtQuick
import qs.core

// Horizontal value slider (0..1). Square handle, thin track.
// Drag, click-to-jump, wheel (±step), and arrow keys when focused.
// Emits `moved(value)` for user changes; `value` is bound by the owner.
Item {
    id: root

    property real value: 0
    property real step: 0.05
    property bool interactive: true
    property color fillColor: Theme.color.text

    signal moved(real value)

    readonly property real visual: drag.pressed ? drag.dragValue : Math.max(0, Math.min(1, value))

    implicitHeight: 20
    implicitWidth: 200
    opacity: interactive ? 1 : 0.4
    activeFocusOnTab: true

    function set(v) {
        v = Math.max(0, Math.min(1, v));
        if (Math.abs(v - value) > 1e-4) root.moved(v);
    }

    Keys.onLeftPressed: set(value - step)
    Keys.onRightPressed: set(value + step)

    Rectangle {
        id: track
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        height: 3
        radius: 1
        color: Theme.color.border

        Rectangle {
            width: root.visual * parent.width
            height: parent.height
            radius: 1
            color: root.fillColor
            Behavior on color { ColorAnimation { duration: Motion.small } }
        }
    }

    Rectangle {
        id: handle
        x: root.visual * (root.width - width)
        anchors.verticalCenter: parent.verticalCenter
        width: 10
        height: 14
        radius: 2
        color: Theme.color.text
        border.width: root.activeFocus ? 2 : 0
        border.color: Theme.color.accent

        Behavior on x { enabled: !drag.pressed; NumberAnimation { duration: Motion.hover; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        id: drag

        property real dragValue: 0

        anchors.fill: parent
        anchors.topMargin: -4
        anchors.bottomMargin: -4
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        function at(mx) { return Math.max(0, Math.min(1, mx / Math.max(1, root.width))); }

        onPressed: m => { dragValue = at(m.x); root.forceActiveFocus(); root.set(dragValue); }
        onPositionChanged: m => { if (pressed) { dragValue = at(m.x); root.set(dragValue); } }
        onWheel: w => root.set(root.value + (w.angleDelta.y > 0 ? root.step : -root.step))
    }
}
