import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core
import qs.components
import qs.services
import qs.panels.bar

// Island layout for one screen, independent of the window that hosts it
// (Surface.qml), so it can be previewed offscreen. Back to front: scrim and
// click-catcher, the bar's outline (strip, island below the strip,
// notification drawer), the bar's modules, the drawer's cards, the island.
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
    // on this screen. Settings and the overview have windows of their own.
    readonly property bool hostsOverlay: {
        const o = ShellState.overlay;
        return o !== "" && o !== "settings" && o !== "overview"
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

    // ── Island ↔ bar ───────────────────────────────────────────────────────
    // Where the island reaches below the strip it is the bar: BarShape draws
    // it into the bar's outline (one fill, one hairline, fillets where it
    // leaves the strip) and the island's own pill fades out over the first
    // few pixels. It stays a pill on top while it would run into the open
    // drawer (narrow screens), and retracts as it fades over a fullscreen
    // window.
    readonly property real islandLeft: islandItem.x + islandItem.width * (1 - islandItem.scale) / 2
    readonly property real islandWidth: islandItem.width * islandItem.scale
    readonly property real islandBelow: Math.max(0, islandItem.y + islandItem.height * islandItem.scale - barBottom)
    readonly property bool islandClear: drawer.height <= 0.5
        || islandLeft + islandWidth + shape.filletRadius * 2 + Theme.space.s <= drawer.x
    property real islandJoinable: islandClear ? 1 : 0
    Behavior on islandJoinable { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
    readonly property real islandJoin: Math.min(1, islandBelow * islandJoinable / 8)
    readonly property real islandHang: islandBelow * islandJoinable * islandItem.opacity

    // Geometry for the host's input mask and blur.
    readonly property real barVisibleHeight: Math.max(0, barBottom)
    readonly property bool islandShown: islandItem.opacity > 0.01
    readonly property rect islandRect: Qt.rect(islandItem.x, islandItem.y, islandItem.width, islandItem.height)
    readonly property real islandRadius: Math.min(islandItem.radius, islandItem.height / 2, islandItem.width / 2)
    // Joined, its lower corners are the outline's.
    readonly property real islandBottomRadius: islandJoin > 0.5 ? shape.ci : islandRadius
    readonly property rect drawerRect: Qt.rect(drawer.x, drawer.y, drawer.width, drawer.height)
    readonly property real drawerRadius: shape.r

    // For previews and checks.
    readonly property Island island: islandItem
    readonly property NotificationDrawer notificationDrawer: drawer
    readonly property BarShape barShape: shape
    readonly property BarContent barContent: bar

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
        islandX: root.islandLeft
        islandWidth: root.islandWidth
        islandHang: root.islandHang
        islandRadius: islandItem.radius
    }

    // OLED: the bar's contents and the resting island drift a pixel now and
    // then, and dim while there's no input (BurnIn).
    property real staticLevel: BurnIn.level
    Behavior on staticLevel { NumberAnimation { duration: BurnIn.dimmed ? Motion.d(1200) : Motion.small; easing.type: Easing.InOutQuad } }

    BarContent {
        id: bar

        x: BurnIn.dx
        y: root.barTop + BurnIn.dy
        width: parent.width
        height: Theme.barHeight
        opacity: root.barReveal * root.staticLevel
        visible: opacity > 0.01
        monitor: root.monitor
        barWindow: root.barWindow
        island: true
        // The island as it is now: modules make way while it's wider.
        // (In the bar's own coordinates, which drift with BurnIn.)
        restLeft: Math.round((root.width - islandItem.restWidth) / 2)
        restRight: restLeft + islandItem.restWidth
        centerLeft: Math.min(restLeft, root.islandLeft - BurnIn.dx)
        centerRight: Math.max(restRight, root.islandLeft + root.islandWidth - BurnIn.dx)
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

        x: Math.round((parent.width - width) / 2) + BurnIn.dx
        y: Math.round((Theme.barHeight - restHeight) / 2) + BurnIn.dy
        restLevel: root.staticLevel
        screenName: root.screenName
        hostsOverlay: root.hostsOverlay
        // The resting pill comes back once the bar is back in place.
        fullscreen: root.fullscreen || root.barReveal < 1
        join: root.islandJoin
        maxHeight: root.height - y - Theme.space.xl
        preload: root.primary
    }
}
