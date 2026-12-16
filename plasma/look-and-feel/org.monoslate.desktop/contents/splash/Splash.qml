import QtQuick
import "../components"

// MONO SLATE splash screen (ksplashqml). ksplash raises `stage` from 1 to 5
// as Plasma starts (6 closes it). Dot wakes up on the way: asleep, then
// awake, then smiling. Under the wordmark a dot per stage fills in, the
// current one a stretched red bar, like the bar's desktop dots.
//
// Test: ksplashqml --test --window org.monoslate.desktop (Esc or a click
// closes it).
Rectangle {
    id: root

    property int stage

    readonly property Tokens tk: Tokens {}
    readonly property int stages: 5

    color: tk.background

    Item {
        id: content
        anchors.fill: parent
        // Fades in once the window manager is up, as Breeze's does.
        opacity: root.stage >= 2 ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Math.round(800 * root.tk.speed); easing.type: Easing.InOutQuad }
        }

        Column {
            anchors.centerIn: parent
            spacing: 36

            Dot {
                anchors.horizontalCenter: parent.horizontalCenter
                dot: 10
                gap: 4
                mood: root.stage < 3 ? "sleep" : root.stage < 5 ? "awake" : "happy"
                animate: root.tk.speed > 0
            }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 22

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "MONO SLATE"
                    color: root.tk.text
                    font.family: root.tk.display
                    font.pixelSize: 44
                    font.weight: Font.Bold
                    font.letterSpacing: 6
                    renderType: Text.NativeRendering
                }

                Row {
                    id: progress
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 8

                    Repeater {
                        model: root.stages

                        Rectangle {
                            required property int index
                            // Stages are 1-based; the one being loaded is next.
                            readonly property bool done: index < root.stage - 1
                            readonly property bool current: index === root.stage - 1

                            width: current ? 22 : 6
                            height: 6
                            radius: 3
                            color: current ? root.tk.accent : done ? root.tk.text : root.tk.border
                            Behavior on width {
                                NumberAnimation { duration: root.tk.animPanel; easing.type: Easing.OutCubic }
                            }
                            Behavior on color { ColorAnimation { duration: root.tk.animSmall } }
                        }
                    }
                }
            }
        }

        Text {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 28 }
            text: "STARTING PLASMA"
            color: root.tk.textMuted
            font.family: root.tk.mono
            font.pixelSize: root.tk.small
            font.letterSpacing: 2.4
            renderType: Text.NativeRendering
        }
    }
}
