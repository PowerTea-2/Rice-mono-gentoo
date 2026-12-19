import QtQuick
import qs.core
import qs.components
import qs.services

// Overview tile: LABEL · big figure · secondary line · history graph.
Rectangle {
    id: root

    property string label
    property string figure
    property string unit: ""
    property string detail: ""
    property var history: []
    property real maximum: 1
    property bool alert: false

    implicitHeight: 96
    radius: Theme.radiusSmall
    color: Theme.color.elevated
    border.width: Theme.hairline
    border.color: Theme.alpha(Theme.color.border, 0.6)
    clip: true

    Graph {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: parent.height * 0.5
        values: root.history
        maximum: root.maximum
        capacity: SystemStats.historyLength
        lineColor: root.alert ? Theme.color.accent : Theme.color.textSecondary
        fillOpacity: 0.08
    }

    Column {
        x: Theme.space.l
        y: Theme.space.m
        width: parent.width - Theme.space.l * 2
        spacing: 0

        Item {
            width: parent.width
            height: 14

            Txt {
                text: root.label
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.4
            }

            Txt {
                anchors.right: parent.right
                text: root.detail
                color: Theme.color.textSecondary
                font.pixelSize: Theme.size.tiny
            }
        }

        Row {
            spacing: 3

            Txt {
                id: figureText
                role: "display"
                text: root.figure
                color: root.alert ? Theme.color.accent : Theme.color.text
                font.pixelSize: 30
                font.weight: Font.Bold
            }

            Txt {
                anchors.baseline: figureText.baseline
                text: root.unit
                color: Theme.color.textSecondary
                font.pixelSize: Theme.size.small
            }
        }
    }
}
