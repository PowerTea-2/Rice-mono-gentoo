import QtQuick
import qs.core

// Grouping surface inside panels: elevated tone, hairline border, optional
// caption row. Children stack vertically below the caption.
Rectangle {
    id: root

    property string title: ""
    property string trailing: ""        // right-aligned caption text
    property int padding: Theme.space.l
    default property alias content: body.data
    property alias spacing: body.spacing

    implicitWidth: 200
    implicitHeight: (title !== "" ? caption.height + Theme.space.s : 0) + body.implicitHeight + padding * 2
    radius: Theme.radiusSmall
    color: Theme.color.elevated
    border.width: Theme.hairline
    border.color: Theme.alpha(Theme.color.border, 0.6)

    Item {
        id: caption
        visible: root.title !== ""
        x: root.padding
        y: root.padding
        width: root.width - root.padding * 2
        height: visible ? 14 : 0

        Txt {
            text: root.title
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.4
        }

        Txt {
            anchors.right: parent.right
            text: root.trailing
            color: Theme.color.textSecondary
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 0.6
        }
    }

    Column {
        id: body
        x: root.padding
        y: root.padding + (root.title !== "" ? caption.height + Theme.space.s : 0)
        width: root.width - root.padding * 2
        spacing: Theme.space.s
    }
}
