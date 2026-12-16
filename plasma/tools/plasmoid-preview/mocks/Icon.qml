import QtQuick

// Kirigami.Icon: a rounded square with the icon name's first letter.
Item {
    id: root

    property var source
    property bool isMask: false
    property color color: "transparent"

    implicitWidth: 16
    implicitHeight: 16

    Rectangle {
        anchors.fill: parent
        radius: 3
        color: "#474747"

        Text {
            anchors.centerIn: parent
            text: String(root.source || "?").charAt(0).toUpperCase()
            color: "#eeeeee"
            font.pixelSize: Math.round(parent.height * 0.62)
            font.bold: true
        }
    }
}
