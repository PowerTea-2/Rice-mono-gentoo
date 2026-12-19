import QtQuick
import qs.core

// Segmented usage bar (0..1): dot-matrix cells, accent past `alertAt`.
Row {
    id: bar

    property real value: 0
    property int segments: 40
    property real alertAt: 0.9

    spacing: 2
    height: 8

    Repeater {
        model: bar.segments

        Rectangle {
            required property int index
            width: (bar.width - bar.spacing * (bar.segments - 1)) / bar.segments
            height: bar.height
            radius: 1
            color: index < Math.round(Math.max(0, Math.min(1, bar.value)) * bar.segments)
                   ? (bar.value >= bar.alertAt ? Theme.color.accent : Theme.color.text)
                   : Theme.color.border
        }
    }
}
