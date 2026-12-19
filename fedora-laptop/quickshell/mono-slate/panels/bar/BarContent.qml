import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import qs.core
import qs.components
import qs.services

// Bar layout, independent of the window that hosts it.
Item {
    id: root

    required property HyprlandMonitor monitor
    // Window used to anchor tray menus.
    required property var barWindow
    // Island layout: the surface draws the background and the island takes
    // the clock's place. `centerLeft` and `centerRight` are its edges as it
    // is now, `restLeft` and `restRight` at rest: while it's wider the window
    // title shortens, and a side that it reaches fades out (wide panels on
    // narrow screens).
    property bool island: false
    property real centerLeft: width / 2
    property real centerRight: width / 2
    property real restLeft: centerLeft
    property real restRight: centerRight
    // For checks.
    readonly property bool leftShown: left.opacity > 0.5
    readonly property bool rightShown: rightRow.opacity > 0.5

    implicitHeight: Theme.barHeight

    Rectangle {
        id: background

        anchors.fill: parent
        visible: !root.island
        color: Theme.barBackground

        // Hairline under the bar.
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Theme.hairline
            color: Theme.color.border
        }
    }

    // ── Left ───────────────────────────────────────────────────────────────
    Row {
        id: left

        anchors { left: parent.left; leftMargin: Theme.space.s; verticalCenter: parent.verticalCenter }
        spacing: Theme.space.s
        opacity: !root.island || root.centerLeft >= root.restLeft - 1
                 || x + workspaces.x + workspaces.width + Theme.space.xl <= root.centerLeft ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }

        Chip {
            anchors.verticalCenter: parent.verticalCenter
            highlighted: ShellState.overlay === "launcher"
            onClicked: ShellState.openLauncher("apps")

            // 3×3 dot-matrix glyph drawn natively, crisp at any scale.
            Grid {
                columns: 3
                spacing: 2
                Repeater {
                    model: 9
                    Rectangle {
                        required property int index
                        width: 3; height: 3; radius: 0.5
                        color: index === 4 ? Theme.color.accent : Theme.color.text
                    }
                }
            }
        }

        Workspaces {
            id: workspaces
            anchors.verticalCenter: parent.verticalCenter
            monitor: root.monitor
        }

        WindowTitle {
            anchors.verticalCenter: parent.verticalCenter
            monitor: root.monitor
            visible: Config.bar.showWindowTitle && title !== ""
            // Never collide with the centred clock (or the island at rest).
            maxWidth: Math.max(0, (root.island ? root.centerLeft : clock.x) - left.x - x - Theme.space.xl)
        }
    }

    // ── Centre ─────────────────────────────────────────────────────────────
    Clock {
        id: clock
        anchors.centerIn: parent
        visible: !root.island
        highlighted: ShellState.dashboardOpen && ShellState.dashboardSection === "overview"
        onClicked: ShellState.showDashboard("overview")
    }

    // ── Right ──────────────────────────────────────────────────────────────
    Row {
        id: rightRow

        anchors { right: parent.right; rightMargin: Theme.space.s; verticalCenter: parent.verticalCenter }
        spacing: Theme.space.xs
        opacity: !root.island || root.centerRight <= root.restRight + 1 || x >= root.centerRight + Theme.space.xl ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }

        // Optional spectrum strip while playing (Settings → Media).
        VisualiserBars {
            anchors.verticalCenter: parent.verticalCenter
            visible: Config.visualiser.enabled && Config.visualiser.inBar && Media.playing
            width: 64
            rows: 4
            dot: 2
        }

        Stat {
            anchors.verticalCenter: parent.verticalCenter
            visible: Config.bar.showCpu
            label: "CPU"
            value: SystemStats.cpuUsage
        }

        Stat {
            anchors.verticalCenter: parent.verticalCenter
            visible: Config.bar.showRam
            label: "RAM"
            value: SystemStats.memUsage
        }

        Stat {
            anchors.verticalCenter: parent.verticalCenter
            visible: Config.bar.showGpu && SystemStats.gpuAvailable
            label: "GPU"
            value: SystemStats.gpuUsage
        }

        Separator {}

        Tray {
            anchors.verticalCenter: parent.verticalCenter
            visible: Config.bar.showTray && SystemTray.items.values.length > 0
            barWindow: root.barWindow
        }

        StatusCluster {
            anchors.verticalCenter: parent.verticalCenter
            // The island shows the recording timer.
            showRecording: !root.island
        }
    }

    component Separator: Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: 1
        height: Theme.size.body
        color: Theme.color.border
    }
}
