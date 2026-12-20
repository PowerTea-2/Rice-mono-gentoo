import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.core
import qs.components
import qs.services
import "layout.js" as Layout

// Mission Control for one monitor: the windows of the workspace on screen,
// side by side and to scale, and the monitor's workspaces along the top.
// progress 0 draws every window exactly where it is, 1 the overview, so a
// gesture can scrub between the two. Overview.qml hosts it; previews load
// it on its own.
//
// Keys: arrows or Tab move the selection, Enter focuses the window, Delete
// closes it, 1-9 and 0 show a workspace, Esc closes the overview.
Item {
    id: root

    property var monitor: null              // HyprlandMonitor
    property real progress: 1
    // Takes clicks and keys: fully open, not while the fingers move it.
    property bool interactive: true
    // False while hidden: no thumbnails, so nothing is captured.
    property bool active: true

    signal closeRequested()

    readonly property bool live: Config.overview.live
    readonly property bool settled: progress >= 1

    readonly property var workspace: monitor ? monitor.activeWorkspace : null
    readonly property string currentTarget: workspace ? String(workspace.id) : ""
    // Hyprland reports window positions in layout pixels across all monitors.
    readonly property real originX: monitor ? monitor.x : 0
    readonly property real originY: monitor ? monitor.y : 0

    // Windows on screen, with where each is now and where it goes.
    readonly property var toplevels: {
        if (!active || !workspace) return [];
        return workspace.toplevels.values.filter(t => Layout.windowRect(t.lastIpcObject, originX, originY) !== null);
    }
    readonly property var real: toplevels.map(t => Layout.windowRect(t.lastIpcObject, originX, originY))
    readonly property var grid: Layout.arrange(real, gridArea, { gap: 32, below: labelHeight, maxScale: 0.85 })

    // Keyboard and hover selection (index into toplevels, -1: none).
    property int selected: -1
    // The window just focused: drawn on top while the overview closes.
    property string raised: ""
    // Workspace tile a dragged window is over ("" when none).
    property string dropHover: ""

    // ── Geometry ───────────────────────────────────────────────────────────
    readonly property int margin: Math.max(Theme.space.xxl, Math.round(width * 0.04))
    readonly property real labelHeight: Theme.space.m + Theme.space.xs + Math.ceil(Theme.size.tiny * 1.5) + Math.ceil(Theme.size.small * 1.6)

    readonly property bool showStrip: Config.overview.workspaces
    readonly property var workspaces: {
        const values = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        return values.filter(w => w.id > 0 && w.monitor === root.monitor).sort((a, b) => a.id - b.id);
    }
    readonly property real aspect: height > 0 ? width / height : 1.6
    readonly property int tileCount: workspaces.length + 1
    readonly property real tileHeight: Math.round(Math.max(28, Math.min(72,
        (width - 2 * margin - (tileCount - 1) * Theme.space.l) / tileCount / aspect)))
    readonly property real tileWidth: Math.round(tileHeight * aspect)
    readonly property real stripTop: Theme.space.xl + Theme.space.s
    readonly property real stripBottom: showStrip ? stripTop + strip.height : 0

    readonly property var gridArea: {
        const top = stripBottom + margin;
        return { x: margin, y: top, w: width - 2 * margin, h: height - top - margin };
    }

    // ── Actions ────────────────────────────────────────────────────────────
    function activate(i: int) {
        const t = toplevels[i];
        if (!t) return;
        raised = t.address;
        WindowControl.focusWindow(t.address);
        closeRequested();
    }

    function closeWindow(address: string) { WindowControl.closeWindow(address); }

    function moveWindow(address: string, target: string) {
        WindowControl.moveWindow(address, target);
        refresh.restart();
    }

    // The workspace on screen again closes the overview, like Esc.
    function showWorkspace(target: string) {
        if (target === currentTarget) {
            closeRequested();
            return;
        }
        WindowControl.showWorkspace(target);
    }

    // The strip tile under (x, y), as a workspace for WindowControl.
    function tileAt(x: real, y: real): string {
        if (!showStrip) return "";
        for (let i = 0; i < stripRow.children.length; i++) {
            const t = stripRow.children[i];
            if (t.target === undefined || !t.visible) continue;
            if (t.contains(t.mapFromItem(root, x, y))) return t.target;
        }
        return "";
    }

    function tileCenter(target: string): point {
        for (let i = 0; i < stripRow.children.length; i++) {
            const t = stripRow.children[i];
            if (t.target === target) return t.mapToItem(root, t.width / 2, root.tileHeight / 2);
        }
        return Qt.point(width / 2, 0);
    }

    // Opened: keys come here, the focused window starts selected.
    function focusPanel() {
        raised = "";
        dropHover = "";
        forceActiveFocus();
        selectActive();
    }

    function selectActive() {
        const i = toplevels.indexOf(Hyprland.activeToplevel);
        selected = i >= 0 ? i : toplevels.length > 0 ? 0 : -1;
    }

    onToplevelsChanged: {
        if (selected >= toplevels.length) selected = toplevels.length - 1;
        else if (selected < 0 && interactive) selectActive();
    }

    function step(dx: int, dy: int) {
        if (toplevels.length === 0) return;
        if (selected < 0) {
            selected = 0;
            return;
        }
        const next = Layout.neighbour(grid, selected, dx, dy);
        if (next >= 0) selected = next;
    }

    // A key press; true when it meant something here.
    function handleKey(k: int): bool {
        if (!interactive) return false;
        const n = toplevels.length;
        if (k === Qt.Key_Escape) closeRequested();
        else if (k === Qt.Key_Left) step(-1, 0);
        else if (k === Qt.Key_Right) step(1, 0);
        else if (k === Qt.Key_Up) step(0, -1);
        else if (k === Qt.Key_Down) step(0, 1);
        else if (k === Qt.Key_Tab) selected = n > 0 ? (selected + 1) % n : -1;
        else if (k === Qt.Key_Backtab) selected = n > 0 ? (selected <= 0 ? n - 1 : selected - 1) : -1;
        else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
            if (selected >= 0) activate(selected);
            else closeRequested();
        }
        else if (k === Qt.Key_Delete) {
            if (selected >= 0) closeWindow(toplevels[selected].address);
        }
        else if (k >= Qt.Key_1 && k <= Qt.Key_9) showWorkspace(String(k - Qt.Key_0));
        else if (k === Qt.Key_0) showWorkspace("10");
        else return false;
        return true;
    }

    Keys.onPressed: event => event.accepted = handleKey(event.key)

    // ── Keeping positions current ──────────────────────────────────────────
    // Window geometry comes from `clients`, which Quickshell only reads on
    // request: once on showing, and after anything that moves windows.
    onActiveChanged: if (active) Hyprland.refreshToplevels()
    readonly property list<string> moves: ["openwindow", "closewindow", "movewindowv2", "changefloatingmode",
        "fullscreen", "workspacev2", "moveworkspacev2", "togglegroup", "moveintogroup", "moveoutofgroup"]

    Timer {
        id: refresh
        interval: 80
        onTriggered: Hyprland.refreshToplevels()
    }
    Connections {
        target: Hyprland
        enabled: root.active
        function onRawEvent(event) {
            if (root.moves.indexOf(event.name) >= 0) refresh.restart();
        }
    }

    // ── Drawing ────────────────────────────────────────────────────────────
    // True black once open: an OLED panel switches those pixels off.
    Rectangle {
        anchors.fill: parent
        color: Theme.color.background
        opacity: Math.min(1, root.progress * 2.5)
    }

    // A click on the background closes.
    MouseArea {
        anchors.fill: parent
        enabled: root.interactive
        onClicked: root.closeRequested()
    }

    // Workspaces, sliding down from the top edge.
    Item {
        id: strip

        visible: root.showStrip && root.active
        x: Math.round((root.width - stripRow.width) / 2)
        y: Math.round(root.stripTop - (1 - root.progress) * (root.stripTop + height))
        width: stripRow.width
        height: stripRow.height
        opacity: root.progress

        Row {
            id: stripRow

            spacing: Theme.space.l

            Repeater {
                model: root.workspaces
                delegate: WorkspaceTile {
                    required property var modelData
                    view: root
                    workspace: modelData
                }
            }
            WorkspaceTile {
                view: root
            }
        }
    }

    // Nothing on this workspace.
    Column {
        x: root.gridArea.x + (root.gridArea.w - width) / 2
        y: root.gridArea.y + (root.gridArea.h - height) / 2
        spacing: Theme.space.m
        visible: opacity > 0
        opacity: root.active && root.settled && root.workspace !== null && root.toplevels.length === 0 ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: Motion.small } }

        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            role: "display"
            text: "NO WINDOWS"
            color: Theme.color.textMuted
            font.pixelSize: Math.round(Theme.size.hero * 0.6)
        }
        Txt {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.workspace ? "WORKSPACE " + (root.workspace.id < 10 ? "0" : "") + root.workspace.id : ""
            color: Theme.color.textDisabled
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.2
        }
    }

    Item {
        anchors.fill: parent

        Repeater {
            model: ScriptModel { values: root.toplevels }
            delegate: OverviewWindow { view: root }
        }
    }
}
