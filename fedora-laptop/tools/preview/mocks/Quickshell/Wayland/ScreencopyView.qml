import QtQuick

// Mock of Quickshell.Wayland ScreencopyView. Instead of a captured frame it
// draws a stand-in window (title strip and text lines, varied by appId).
Item {
    id: root

    property var captureSource: null
    property bool live: false
    property bool paintCursor: false
    property size constraintSize
    readonly property bool hasContent: captureSource !== null && captureSource !== undefined
    readonly property size sourceSize: Qt.size(width, height)
    signal stopped()
    function captureFrame() {}

    readonly property string appId: hasContent && captureSource.appId ? captureSource.appId : ""
    readonly property int seed: Array.from(appId).reduce((h, c) => (h * 31 + c.charCodeAt(0)) % 997, 7)

    Rectangle {
        anchors.fill: parent
        visible: root.hasContent
        color: "#0B0B0B"

        Rectangle {
            width: parent.width
            height: Math.max(6, parent.height * 0.05)
            color: "#161616"
        }
        Column {
            x: parent.width * 0.05
            y: parent.height * 0.1
            spacing: Math.max(2, parent.height * 0.03)
            Repeater {
                model: 12
                delegate: Rectangle {
                    required property int index
                    width: root.width * (0.2 + ((root.seed * (index + 3)) % 60) / 100)
                    height: Math.max(1, root.height * 0.018)
                    radius: height / 2
                    color: index % 5 === 0 ? "#5A5A5A" : "#2E2E2E"
                }
            }
        }
    }
}
