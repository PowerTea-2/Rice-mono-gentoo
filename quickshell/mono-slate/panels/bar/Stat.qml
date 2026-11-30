import QtQuick
import qs.core
import qs.components

// Compact telemetry readout: LABEL ▮▮▮▯▯ 42
Chip {
    id: root

    property string label
    property real value: 0          // 0..1, drives the meter
    property string readout: Math.round(value * 100).toString()

    interactive: false
    spacing: Theme.space.s

    Txt {
        text: root.label
        color: Theme.color.textMuted
        font.pixelSize: Theme.size.tiny
        font.letterSpacing: 1.2
    }

    Meter {
        anchors.verticalCenter: parent.verticalCenter
        value: root.value
    }

    Txt {
        id: readoutText
        text: root.readout
        color: root.value >= 0.9 ? Theme.color.accent : Theme.color.text
        font.pixelSize: Theme.size.small
        horizontalAlignment: Text.AlignLeft
        // Fixed width so neighbours don't shift as digits change.
        width: Math.max(implicitWidth, metrics.width)

        TextMetrics {
            id: metrics
            font: readoutText.font
            text: "100"
        }
    }
}
