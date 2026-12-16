import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core
import qs.components
import qs.services
import qs.panels.bar

// Island layout for one screen, independent of the window that hosts it
// (Surface.qml), so it can be previewed offscreen. Back to front: scrim and
// click-catcher, the bar's outline (strip + notification drawer), the bar's
// modules, the drawer's cards, the island.
Item {
    id: root

    required property HyprlandMonitor monitor
    // Window used to anchor tray menus.
    required property var barWindow
    property string screenName: ""
    // Build panels ahead of time (the first screen does).
    property bool primary: true
    // A fullscreen window covers this screen: the bar steps aside and only
    // transient activity shows.
    property bool fullscreen: false

    // A panel (launcher, dashboard, session, notification center) is open
    // on this screen.
    readonly property bool hostsOverlay: {
        const o = ShellState.overlay;
        return o !== "" && o !== "settings"
            && (ShellState.overlayScreen === "" || ShellState.overlayScreen === screenName);
    }
    // While a panel is open the whole surface takes input: a click outside
    // the panel closes it.
    readonly property bool modal: hostsOverlay
    // Something worth mapping the surface for over a fullscreen window.
    readonly property bool active: hostsOverlay || islandItem.busy || drawer.height > 0.5

    // Bar strip: slides up out of the way over a fullscreen window.
    property real barReveal: fullscreen ? 0 : 1
    Behavior on barReveal {
        NumberAnimation {
            duration: root.fullscreen ? Motion.dismiss : Motion.panel
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.fullscreen ? Motion.curveExit : Motion.curveEnter
        }
    }
    readonly property real barTop: Math.round((barReveal - 1) * Theme.barHeight)
    readonly property real barBottom: barTop + Theme.barHeight

    // Geometry for the host's input mask and blur.
    readonly property real barVisibleHeight: Math.max(0, barBottom)
    readonly property bool islandShown: islandItem.opacity > 0.01
    readonly property rect islandRect: Qt.rect(islandItem.x, islandItem.y, islandItem.width, islandItem.height)
    readonly property real islandRadius: Math.min(islandItem.radius, islandItem.height / 2, islandItem.width / 2)
    readonly property rect drawerRect: Qt.rect(drawer.x, drawer.y, drawer.width, drawer.height)
    readonly property real drawerRadius: shape.r

    // For previews and checks.
    readonly property Island island: islandItem
    readonly property NotificationDrawer notificationDrawer: drawer
    readonly property BarShape barShape: shape

    // ── Scrim + click-catcher ──────────────────────────────────────────────
    Rectangle {
        anchors.fill: parent
        color: Theme.color.background
        readonly property real level: ShellState.overlay === "launcher" ? Math.max(0, Math.min(0.8, Config.launcher.scrim))
                                     : ShellState.overlay === "session" ? 0.72 : 0
        opacity: root.hostsOverlay ? level : 0
        visible: opacity > 0.001
        Behavior on opacity { NumberAnimation { duration: Motion.panel; easing.type: Easing.OutCubic } }
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.modal
        onClicked: ShellState.closeOverlay()
    }

    // ── Bar ────────────────────────────────────────────────────────────────
    BarShape {
        id: shape
        anchors.fill: parent
        barTop: root.barTop
        drawerWidth: drawer.width
        drawerHeight: drawer.height
    }

    BarContent {
        id: bar

        y: root.barTop
        width: parent.width
        height: Theme.barHeight
        opacity: root.barReveal
        visible: opacity > 0.01
        monitor: root.monitor
        barWindow: root.barWindow
        island: true
        centerLeft: (width - islandItem.restWidth) / 2
    }

    // ── Notification drawer ────────────────────────────────────────────────
    NotificationDrawer {
        id: drawer

        x: parent.width - width
        y: root.barBottom
        screenName: root.screenName
        hostsCenter: root.hostsOverlay && ShellState.overlay === "notifications"
        maxHeight: root.height - root.barBottom - Theme.space.xl
        preload: root.primary
    }

    // ── Island ─────────────────────────────────────────────────────────────
    Island {
        id: islandItem

        x: Math.round((parent.width - width) / 2)
        y: Math.round((Theme.barHeight - restHeight) / 2)
        screenName: root.screenName
        hostsOverlay: root.hostsOverlay
        fullscreen: root.fullscreen
        maxHeight: root.height - y - Theme.space.xl
        preload: root.primary
    }
}
