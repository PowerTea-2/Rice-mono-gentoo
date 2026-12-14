import QtQuick

// KWin.WindowThumbnail: a sketch of the window that wId names (from the
// mockWindows context property): a title strip and its kind of content.
Item {
    id: root

    property var wId
    readonly property var win: (typeof mockWindows !== "undefined" && mockWindows[root.wId]) || ({ kind: "blank" })
    readonly property real u: width / 208

    clip: true

    Rectangle {
        anchors.fill: parent
        color: "#141414"
    }
    // Title strip with the three window controls on the right.
    Rectangle {
        id: titleBar
        width: parent.width
        height: Math.round(9 * root.u)
        color: "#1b1b1b"
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 4 * root.u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3 * root.u
            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    width: 3 * root.u; height: width; radius: width / 2
                    color: index === 2 ? "#d71921" : "#4a4a4a"
                }
            }
        }
    }
    // Terminal: prompt lines in the mono grey ramp.
    Column {
        visible: root.win.kind === "terminal"
        x: 6 * root.u; y: titleBar.height + 6 * root.u
        spacing: 4 * root.u
        Repeater {
            model: [0.55, 0.8, 0.35, 0.7, 0.62, 0.25, 0.48, 0.75, 0.3]
            Rectangle {
                required property var modelData
                required property int index
                width: (root.width - 12 * root.u) * modelData; height: 3 * root.u; radius: 1
                color: index % 3 === 0 ? "#eeeeee" : index === 8 ? "#d71921" : "#707070"
            }
        }
    }
    // Files: a sidebar and a grid of folders.
    Item {
        visible: root.win.kind === "files"
        anchors.fill: parent
        anchors.topMargin: titleBar.height
        Rectangle { width: 48 * root.u; height: parent.height; color: "#171717" }
        Column {
            x: 6 * root.u; y: 6 * root.u; spacing: 5 * root.u
            Repeater {
                model: 6
                Rectangle { width: 34 * root.u; height: 3 * root.u; radius: 1; color: index === 1 ? "#eeeeee" : "#4a4a4a"; required property int index }
            }
        }
        Grid {
            x: 58 * root.u; y: 8 * root.u
            columns: 5; spacing: 9 * root.u
            Repeater {
                model: 10
                Rectangle { width: 20 * root.u; height: 16 * root.u; radius: 2 * root.u; color: "#333333" }
            }
        }
    }
    // Browser: address bar, a heading, text blocks.
    Item {
        visible: root.win.kind === "web"
        anchors.fill: parent
        anchors.topMargin: titleBar.height
        Rectangle { x: 6 * root.u; y: 4 * root.u; width: parent.width - 12 * root.u; height: 7 * root.u; radius: 3 * root.u; color: "#202020" }
        Rectangle { x: 20 * root.u; y: 22 * root.u; width: 90 * root.u; height: 8 * root.u; radius: 1; color: "#eeeeee" }
        Column {
            x: 20 * root.u; y: 38 * root.u; spacing: 4 * root.u
            Repeater {
                model: [1, 0.95, 0.9, 0.6, 0, 1, 0.85, 0.4]
                Rectangle { required property var modelData; width: 168 * root.u * modelData; height: 3 * root.u; radius: 1; color: "#707070" }
            }
        }
    }
    // Media: artwork square and a progress bar.
    Item {
        visible: root.win.kind === "media"
        anchors.fill: parent
        anchors.topMargin: titleBar.height
        Rectangle { x: 14 * root.u; y: 14 * root.u; width: 70 * root.u; height: width; radius: 3 * root.u; color: "#252525"
            Rectangle { anchors.centerIn: parent; width: 22 * root.u; height: width; radius: width / 2; color: "#d71921" } }
        Rectangle { x: 96 * root.u; y: 30 * root.u; width: 80 * root.u; height: 6 * root.u; radius: 1; color: "#eeeeee" }
        Rectangle { x: 96 * root.u; y: 42 * root.u; width: 54 * root.u; height: 4 * root.u; radius: 1; color: "#707070" }
        Rectangle { x: 96 * root.u; y: 70 * root.u; width: 96 * root.u; height: 2 * root.u; color: "#333333"
            Rectangle { width: parent.width * 0.4; height: parent.height; color: "#eeeeee" } }
    }
}
