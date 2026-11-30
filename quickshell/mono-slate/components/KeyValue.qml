import QtQuick
import qs.core

// "LABEL ........ value" readout row for technical details.
Item {
    id: root

    property string label
    property string value
    property color valueColor: Theme.color.text

    width: parent ? parent.width : 200
    implicitHeight: 18

    Txt {
        id: l
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        color: Theme.color.textMuted
        font.pixelSize: Theme.size.tiny
        font.letterSpacing: 1.2
    }

    Txt {
        anchors { left: l.right; leftMargin: Theme.space.m; right: parent.right; verticalCenter: parent.verticalCenter }
        horizontalAlignment: Text.AlignRight
        text: root.value
        color: root.valueColor
        font.pixelSize: Theme.size.small
    }
}
