import QtQuick
import QtQuick.Window
import qs.core
import qs.components
import qs.services

// Preview: Dot in each mood (large), plus the spectrum.
Window {
    width: 720
    height: 300
    visible: true
    color: Theme.color.surface

    Component.onCompleted: {
        const n = Visualiser.bars;
        Visualiser.values = Array.from({ length: n }, (_, i) => Math.max(0.05, Math.exp(-i / 7) * 0.9 + 0.25 * Math.abs(Math.sin(i * 1.7))));
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 24
        spacing: 60
        Repeater {
            model: ["sleep", "idle", "dance"]
            Column {
                required property string modelData
                spacing: 10
                Mascot { forceMood: parent.modelData; dot: 9; gap: 3 }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; text: parent.modelData.toUpperCase(); color: Theme.color.textMuted; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.4 }
            }
        }
    }

    VisualiserBars {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 24 }
        rows: 8
        dot: 5
    }
}
