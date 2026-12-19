import QtQuick
import QtQuick.Window
import qs.core
import qs.services
import qs.panels.session

// Preview: session menu. QUERY=armed shows the confirmation state.
Window {
    width: 900
    height: 480
    visible: true
    color: "#000"

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#3a3d42" }
            GradientStop { position: 1.0; color: "#1c1f24" }
        }
    }
    Rectangle { anchors.fill: parent; color: Theme.color.background; opacity: 0.72 }

    SessionContent {
        id: content
        anchors.centerIn: parent
        Component.onCompleted: {
            SystemInfo.hostname = "localhost";
            SystemInfo.uptime = 11520;
            if (previewQuery === "armed") { current = 4; armed = "shutdown"; }
            else current = 0;
        }
    }
}
