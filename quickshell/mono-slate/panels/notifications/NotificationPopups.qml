import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core
import qs.services

// Popup stack, top-right of the focused monitor, below the bar.
// The window is exactly as large as the stack, so it never blocks clicks
// elsewhere. Hidden while the notification center is open.
PanelWindow {
    id: win

    readonly property var shown: ShellState.notificationsOpen ? []
        : Notifications.popups.slice(0, Math.max(1, Config.notifications.maxPopups))

    function focusedScreen() {
        const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        const screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++)
            if (screens[i].name === name) return screens[i];
        return screens.length > 0 ? screens[0] : null;
    }

    // Follow focus only while empty, so a visible stack never jumps monitors.
    onShownChanged: if (shown.length > 0 && !visible) screen = focusedScreen()

    visible: shown.length > 0 || list.count > 0
    anchors { top: true; right: true }
    margins { top: Theme.space.m; right: Theme.space.m }
    exclusionMode: ExclusionMode.Normal
    implicitWidth: Config.notifications.width
    implicitHeight: Math.max(1, list.contentHeight)
    color: "transparent"

    WlrLayershell.namespace: "mono-slate-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    ListView {
        id: list

        anchors.fill: parent
        interactive: false
        spacing: Theme.space.s
        model: ScriptModel { values: win.shown }

        // Slide in from the right; collapse out.
        add: Transition {
            NumberAnimation { property: "x"; from: 40; to: 0; duration: Motion.small; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveEnter }
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.small; easing.type: Easing.OutCubic }
        }
        remove: Transition {
            NumberAnimation { property: "x"; to: 40; duration: Motion.dismiss; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveExit }
            NumberAnimation { property: "opacity"; to: 0; duration: Motion.dismiss; easing.type: Easing.InCubic }
        }
        displaced: Transition {
            NumberAnimation { property: "y"; duration: Motion.small; easing.type: Easing.OutCubic }
        }

        delegate: NotificationCard {
            required property var modelData
            width: ListView.view.width
            entry: modelData
            elevated: true
            onDismissRequested: Notifications.dismiss(modelData)
            onHideRequested: Notifications.hidePopup(modelData)
        }
    }
}
