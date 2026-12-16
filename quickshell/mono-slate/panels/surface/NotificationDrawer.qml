import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services
import qs.panels.notifications

// Notification drawer (island layout): the bar's right end grows down into
// a sheet that carries the popups and opens further into the notification
// center. BarShape draws the sheet as part of the bar's outline; this item
// holds the contents and owns the animated size.
Item {
    id: root

    property string screenName: ""
    // The notification center is open on this screen.
    property bool hostsCenter: false
    property real maxHeight: 800
    // Build the center ahead of time (see Island.preload).
    property bool preload: true

    readonly property real pad: Theme.space.l
    readonly property var shown: ShellState.notificationsOpen ? []
        : Notifications.popups.slice(0, Math.max(1, Config.notifications.maxPopups))
    readonly property bool popupsHere: IslandState.popupScreen === "" || IslandState.popupScreen === screenName
    readonly property real targetHeight: hostsCenter
        ? Math.min(maxHeight, centerLoader.item ? centerLoader.item.fullHeight : 160)
        : popupsHere && list.count > 0 ? Math.min(maxHeight, list.contentHeight + pad * 2) : 0

    // Shrinking uses the firm spring (latched when the target changes).
    property bool shrinking: false
    onTargetHeightChanged: shrinking = targetHeight < height

    width: Config.notifications.width + pad * 2
    height: targetHeight
    clip: true

    Behavior on height {
        enabled: Motion.enabled
        SpringAnimation { spring: Motion.spring; damping: root.shrinking ? Motion.springDampingFirm : Motion.springDamping; epsilon: 0.25 }
    }

    property bool wantCenter: preload
    onHostsCenterChanged: {
        if (!hostsCenter) return;
        wantCenter = true;
        Notifications.checkConflict();
        Notifications.markRead();
        if (centerLoader.item) centerLoader.item.focusPanel();
    }

    // Clicks on the sheet's background stay here (and don't close a panel).
    MouseArea { anchors.fill: parent }

    // ── Popups ─────────────────────────────────────────────────────────────
    ListView {
        id: list

        x: root.pad
        y: root.pad
        width: Config.notifications.width
        height: contentHeight
        interactive: false
        spacing: Theme.space.s
        model: ScriptModel { values: root.popupsHere ? root.shown : [] }
        opacity: root.hostsCenter ? 0 : 1
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Motion.dismiss; easing.type: Easing.OutCubic } }

        // New cards drop out of the bar; dismissed ones slide off right.
        add: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Motion.small; easing.type: Easing.OutCubic }
            NumberAnimation { property: "scale"; from: 0.94; to: 1; duration: Motion.panel; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveEnter }
        }
        remove: Transition {
            NumberAnimation { property: "x"; to: 48; duration: Motion.dismiss; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curveExit }
            NumberAnimation { property: "opacity"; to: 0; duration: Motion.dismiss; easing.type: Easing.InCubic }
        }
        displaced: Transition {
            NumberAnimation { property: "y"; duration: Motion.small; easing.type: Easing.OutCubic }
        }

        delegate: NotificationCard {
            required property var modelData
            width: ListView.view.width
            entry: modelData
            countdown: true
            onDismissRequested: Notifications.dismiss(modelData)
            onHideRequested: Notifications.hidePopup(modelData)
        }
    }

    // ── Notification center ────────────────────────────────────────────────
    Loader {
        id: centerLoader

        width: root.width
        active: root.wantCenter
        asynchronous: true
        // Fades in as the sheet reaches its height, out quickly on close.
        property real presence: root.hostsCenter ? 1 : 0
        Behavior on presence { NumberAnimation { duration: Motion.d(120); easing.type: Easing.OutCubic } }
        readonly property real reveal: Math.max(0, Math.min(1, root.height / Math.max(1, root.targetHeight) * 1.5 - 0.5))
        opacity: presence * (root.hostsCenter ? reveal : 1)
        visible: opacity > 0.01
        enabled: root.hostsCenter
        onLoaded: if (root.hostsCenter) item.focusPanel()

        sourceComponent: NotificationCenterContent {
            width: root.width
            maxHeight: root.maxHeight
            progress: 1
            color: "transparent"
            border.width: 0
            radius: 0
            onCloseRequested: ShellState.closeOverlay()
        }
    }
}
