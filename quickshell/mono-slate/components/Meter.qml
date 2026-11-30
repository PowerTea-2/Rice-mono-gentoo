import QtQuick
import qs.core

// Segmented dot-matrix meter: `segments` cells, filled proportionally to
// `value` (0..1). Crosses into accent above `alertAt`.
Row {
    id: root

    property real value: 0
    property int segments: 5
    property real alertAt: 0.9
    property int cell: 3

    spacing: 1

    readonly property int lit: Math.round(Math.max(0, Math.min(1, value)) * segments)
    readonly property color litColor: value >= alertAt ? Theme.color.accent : Theme.color.text

    Repeater {
        model: root.segments

        Rectangle {
            required property int index

            anchors.verticalCenter: parent.verticalCenter
            width: root.cell
            height: root.cell * 3
            radius: 0.5
            color: index < root.lit ? root.litColor : Theme.color.border

            Behavior on color { ColorAnimation { duration: Motion.hover } }
        }
    }
}
