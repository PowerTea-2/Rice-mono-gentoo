import QtQuick
Item { property alias source: img.source; property alias asynchronous: img.asynchronous; property alias status: img.status; property real implicitSize; implicitWidth: implicitSize; implicitHeight: implicitSize
    Image { id: img; anchors.fill: parent; fillMode: Image.PreserveAspectFit } }
