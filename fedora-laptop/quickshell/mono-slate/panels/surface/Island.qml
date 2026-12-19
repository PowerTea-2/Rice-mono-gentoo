import QtQuick
import Quickshell
import qs.core
import qs.components
import qs.services
import qs.panels.dashboard
import qs.panels.launcher
import qs.panels.osd
import qs.panels.session

// The dynamic island: the bar's centre clock as one shape that morphs into
// whatever needs attention, then back. At rest a pill holding the clock
// (recording / now playing tucked in on either side); it grows into the
// volume, microphone, Caps Lock or backlight level, a battery or power
// profile change, a track change, a media peek on hover, and the launcher,
// dashboard or session menu. Width, height and
// corner radius ride the same spring, so every change warps through the
// same motion; contents fade in as the shape arrives.
//
// Once it reaches below the bar it is the bar: the surface draws it into
// the bar's outline (BarShape) and `join` fades the pill drawn here.
Item {
    id: root

    property string screenName: ""
    // A panel is open on this screen.
    property bool hostsOverlay: false
    // A fullscreen window covers the screen: only activity shows.
    property bool fullscreen: false
    property real maxHeight: 900
    // Build the panels ahead of time (one screen does; others build them
    // the first time a panel opens there).
    property bool preload: true
    // 0 → 1 as the island joins the bar's outline (SurfaceContent): its own
    // pill fades out.
    property real join: 0
    // Opacity of the resting contents (OLED idle dim, BurnIn).
    property real restLevel: 1

    readonly property real padX: Theme.space.l + 2
    readonly property real restHeight: Math.max(18, Theme.barHeight - Theme.space.m)
    readonly property real restWidth: compact.implicitWidth + padX * 2

    readonly property bool transientHere: IslandState.kind !== ""
        && (IslandState.screen === "" || IslandState.screen === screenName)
    // Last transient kind, kept while its view fades out.
    property string shownKind: "volume"
    readonly property real osdWidth: shownKind === "caps" ? 250
        : shownKind === "profile" ? 270
        : shownKind === "battery" ? 330 : 300

    // Hover: after a short dwell, a player's controls (Settings → Bar).
    readonly property bool canPeek: Config.bar.islandPeek && Media.available && !hostsOverlay
                                    && !transientHere && !fullscreen
    property bool peeking: false

    // What the island shows, highest priority first.
    readonly property string view: {
        if (hostsOverlay) {
            switch (ShellState.overlay) {
            case "launcher": return "launcher";
            case "dashboard": return "dashboard";
            case "session": return "session";
            }
        }
        if (transientHere) return IslandState.kind === "media" ? "track" : "osd";
        if (peeking && canPeek) return "peek";
        return "compact";
    }
    readonly property bool panel: view === "launcher" || view === "dashboard" || view === "session"
    // Showing activity, not just the clock (keeps the surface mapped over a
    // fullscreen window).
    readonly property bool busy: view !== "compact" && view !== "peek"
    // Over a fullscreen window the resting pill steps aside.
    readonly property bool hidden: fullscreen && !busy

    // Target shape for the current view.
    readonly property size target: {
        switch (view) {
        case "launcher":
            return launcherLoader.item ? Qt.size(launcherLoader.item.width, launcherLoader.item.height) : Qt.size(560, 440);
        case "dashboard":
            return dashLoader.item ? Qt.size(dashLoader.item.width, Math.min(maxHeight, dashLoader.item.fullHeight)) : Qt.size(460, 520);
        case "session":
            return sessionLoader.item ? Qt.size(sessionLoader.item.implicitWidth + Theme.space.xxl * 2,
                                                sessionLoader.item.implicitHeight + Theme.space.xxl * 2) : Qt.size(720, 320);
        case "track": return Qt.size(360, 60);
        case "osd": return Qt.size(osdWidth, 44);
        case "peek": return Qt.size(400, peekCard.implicitHeight);
        default: return Qt.size(restWidth, restHeight);
        }
    }
    // A pill at rest and for levels; rounder rectangles for anything taller.
    readonly property real targetRadius: Theme.radius === 0 ? 0
        : panel ? Theme.radius + 12 : Math.min(target.height / 2, 22)

    // 0 → 1 as the shape reaches its target; contents fade in with it.
    readonly property real arrival: {
        const span = Math.max(16, 0.3 * Math.max(target.width, target.height));
        const off = Math.max(Math.abs(width - target.width - kick), Math.abs(height - target.height));
        return Math.max(0, Math.min(1, 1 - off / span));
    }

    // A small push on a repeat (another volume step): the spring bounces.
    property real kick: 0
    Timer { id: kickBack; interval: Motion.d(90); onTriggered: root.kick = 0 }
    Connections {
        target: IslandState
        function onSerialChanged() {
            if (root.view === "osd" && root.transientHere && Motion.enabled) {
                root.kick = 10;
                kickBack.restart();
            }
        }
        function onKindChanged() { if (IslandState.kind !== "") root.shownKind = IslandState.kind; }
    }

    // Shrinking uses the firm spring (latched when the target changes).
    property bool shrinkW: false
    property bool shrinkH: false
    onTargetChanged: {
        shrinkW = target.width < width;
        shrinkH = target.height < height;
    }

    width: target.width + kick
    height: target.height
    property real radius: targetRadius

    Behavior on width {
        enabled: Motion.enabled
        SpringAnimation { spring: Motion.spring; damping: root.shrinkW ? Motion.springDampingFirm : Motion.springDamping; epsilon: 0.25 }
    }
    Behavior on height {
        enabled: Motion.enabled
        SpringAnimation { spring: Motion.spring; damping: root.shrinkH ? Motion.springDampingFirm : Motion.springDamping; epsilon: 0.25 }
    }
    Behavior on radius {
        enabled: Motion.enabled
        SpringAnimation { spring: Motion.spring; damping: Motion.springDampingFirm; epsilon: 0.1 }
    }

    // Hidden over fullscreen; a slight sink while pressed at rest.
    opacity: hidden ? 0 : 1
    scale: (hidden ? 0.85 : 1) * (area.pressed && view === "compact" ? Motion.pressScale : 1)
    transformOrigin: Item.Top
    Behavior on opacity { NumberAnimation { duration: Motion.small; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Motion.press; easing.type: Easing.OutCubic } }

    // ── Opening a panel ────────────────────────────────────────────────────
    property bool wantLauncher: preload
    property bool wantDash: preload
    property bool wantSession: preload

    function opened() {
        switch (view) {
        case "launcher":
            wantLauncher = true;
            // Once the launcher face is visible, so its field can take focus.
            Qt.callLater(() => { if (root.view === "launcher" && launcherLoader.item) launcherLoader.item.reset(); });
            break;
        case "dashboard":
            wantDash = true;
            if (dashLoader.item) dashLoader.item.focusPanel();
            break;
        case "session":
            wantSession = true;
            if (sessionLoader.item) sessionLoader.item.reset();
            break;
        }
    }
    onViewChanged: opened()

    // While peeking at media the spectrum runs.
    readonly property bool peekShown: view === "peek"
    onPeekShownChanged: Visualiser.peek = peekShown
    Component.onDestruction: if (peekShown) Visualiser.peek = false

    // The pointer on a transient holds it.
    readonly property bool holding: hover.hovered && transientHere
    onHoldingChanged: IslandState.held = holding

    onCanPeekChanged: if (!canPeek) peeking = false

    HoverHandler {
        id: hover
        onHoveredChanged: {
            if (hovered) {
                peekOut.stop();
                if (root.canPeek) peekIn.restart();
            } else {
                peekIn.stop();
                if (root.peeking) peekOut.restart();
            }
        }
    }
    Timer { id: peekIn; interval: 350; onTriggered: root.peeking = root.canPeek && hover.hovered }
    Timer { id: peekOut; interval: 300; onTriggered: root.peeking = false }

    // ── Shape ──────────────────────────────────────────────────────────────
    // The pill, while the island sits inside the bar.
    Rectangle {
        anchors.fill: parent
        opacity: 1 - root.join
        visible: opacity > 0.001
        radius: Math.max(0, Math.min(root.radius, height / 2, width / 2))
        color: hover.hovered && root.view === "compact"
               ? Theme.alpha(Theme.color.elevated, Math.min(1, Theme.panelOpacity + 0.08))
               : Theme.alpha(Theme.color.surface, Math.min(1, Theme.panelOpacity + 0.08))
        border.width: Theme.hairline
        border.color: Theme.color.border
        Behavior on color { ColorAnimation { duration: Motion.hover; easing.type: Easing.OutCubic } }
    }

    // Clicks on the shape itself (views' own controls take theirs first).
    // At rest: the dashboard. On a level: audio. On media: the media page.
    // Middle click: play / pause.
    MouseArea {
        id: area

        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: root.panel ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton) {
                if (!root.panel && Media.player && Media.player.canTogglePlaying) Media.player.togglePlaying();
                return;
            }
            switch (root.view) {
            case "compact": ShellState.showDashboard("overview"); break;
            case "osd": ShellState.showDashboard("audio"); break;
            case "track":
            case "peek": ShellState.showDashboard("media"); break;
            }
        }
    }

    // ── Views ──────────────────────────────────────────────────────────────
    Item {
        id: views

        anchors.fill: parent
        clip: true

        Face {
            name: "compact"; current: root.view; arrival: root.arrival
            anchors.centerIn: parent
            width: compact.implicitWidth
            height: root.restHeight
            IslandCompact { id: compact; anchors.centerIn: parent; opacity: root.restLevel }
        }

        Face {
            name: "osd"; current: root.view; arrival: root.arrival
            anchors.centerIn: parent
            width: osdCard.width
            height: osdCard.height
            OsdCard {
                id: osdCard
                kind: root.shownKind === "media" ? "volume" : root.shownKind
                width: root.osdWidth
                height: 44
                color: "transparent"
                border.width: 0
            }
        }

        Face {
            name: "track"; current: root.view; arrival: root.arrival
            anchors.centerIn: parent
            width: trackCard.width
            height: trackCard.height
            OsdCard {
                id: trackCard
                kind: "media"
                width: 360
                height: 60
                color: "transparent"
                border.width: 0
            }
        }

        Face {
            name: "peek"; current: root.view; arrival: root.arrival
            anchors.centerIn: parent
            width: 400
            height: peekCard.implicitHeight
            MediaCard {
                id: peekCard
                anchors.fill: parent
                compact: true
                color: "transparent"
                border.width: 0
            }
        }

        Face {
            name: "launcher"; current: root.view; arrival: root.arrival
            anchors.horizontalCenter: parent.horizontalCenter
            width: launcherLoader.width
            height: launcherLoader.height
            transformOrigin: Item.Top
            Loader {
                id: launcherLoader
                active: root.wantLauncher
                asynchronous: true
                onLoaded: if (root.view === "launcher") item.reset()
                sourceComponent: LauncherContent {
                    progress: 1
                    color: "transparent"
                    border.width: 0
                    onCloseRequested: ShellState.closeOverlay()
                }
            }
        }

        Face {
            name: "dashboard"; current: root.view; arrival: root.arrival
            anchors.horizontalCenter: parent.horizontalCenter
            width: dashLoader.width
            height: dashLoader.height
            transformOrigin: Item.Top
            Loader {
                id: dashLoader
                active: root.wantDash
                asynchronous: true
                onLoaded: if (root.view === "dashboard") item.focusPanel()
                sourceComponent: DashboardContent {
                    progress: 1
                    maxHeight: root.maxHeight
                    color: "transparent"
                    border.width: 0
                    onCloseRequested: ShellState.closeOverlay()
                }
            }
        }

        Face {
            name: "session"; current: root.view; arrival: root.arrival
            anchors.horizontalCenter: parent.horizontalCenter
            width: sessionLoader.width + Theme.space.xxl * 2
            height: sessionLoader.height + Theme.space.xxl * 2
            transformOrigin: Item.Top
            Loader {
                id: sessionLoader
                anchors.centerIn: parent
                active: root.wantSession
                asynchronous: true
                onLoaded: if (root.view === "session") item.reset()
                sourceComponent: SessionContent {
                    progress: 1
                    onCloseRequested: ShellState.closeOverlay()
                }
            }
        }
    }

    // One of the island's faces. Fades in as the shape arrives at its size,
    // out quickly when replaced; only the current one takes input.
    component Face: Item {
        property string name
        property string current
        property real arrival: 1
        readonly property bool isCurrent: current === name
        property real presence: isCurrent ? 1 : 0

        Behavior on presence {
            id: fade
            NumberAnimation { duration: fade.targetValue > 0.5 ? Motion.d(220) : Motion.d(90); easing.type: Easing.OutCubic }
        }
        opacity: presence * (isCurrent ? arrival : 1)
        visible: isCurrent || presence > 0.01
        enabled: isCurrent
        scale: 0.95 + 0.05 * presence
    }
}
