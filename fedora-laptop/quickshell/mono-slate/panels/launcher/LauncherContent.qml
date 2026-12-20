import QtQuick
import qs.core
import qs.components
import qs.services

// Launcher card: search field, result list, key hints.
// Window-agnostic so it can be previewed and reused.
Rectangle {
    id: root

    // 0 = hidden, 1 = shown. Driven by the host window.
    property real progress: 1
    property string query: ""
    property alias text: input.text
    readonly property bool clipMode: ShellState.launcherMode === "clipboard"
    readonly property bool wallMode: ShellState.launcherMode === "wallpapers"
    readonly property var results: clipMode ? Clipboard.search(query)
                                  : wallMode ? Wallpapers.search(query) : Apps.search(query)
    readonly property int rowHeight: 44
    // The active result view: thumbnail grid for wallpapers, list otherwise.
    readonly property var view: wallMode ? grid : list
    readonly property string actionLabel: {
        const r = results[view.currentIndex];
        return !r ? "OPEN" : r.kind === "calc" || r.kind === "clip" ? "COPY"
             : r.kind === "command" || r.kind === "action" ? "RUN" : r.kind === "wallpaper" ? "SET"
             : r.kind === "web" ? "SEARCH" : "OPEN";
    }

    signal closeRequested()

    function reset() {
        openedAt = Date.now();
        if (clipMode) Clipboard.refresh();
        if (wallMode) Wallpapers.refresh();
        input.text = "";
        view.currentIndex = wallMode ? Math.max(0, results.findIndex(w => w.path === Wallpapers.current)) : 0;
        view.positionViewAtIndex(view.currentIndex, ListView.Contain);
        input.forceActiveFocus();
    }

    function activateCurrent() {
        const row = results[view.currentIndex];
        if (!row) return;
        if (row.kind === "clip") {
            Clipboard.copy(row);
            root.closeRequested();
        } else if (row.kind === "wallpaper") {
            // Stays open: try a few, Esc when happy.
            Wallpapers.apply(row);
        } else if (Apps.activate(row)) {
            root.closeRequested();
        }
    }

    // Switching mode while open (e.g. Super+V over the app launcher).
    Connections {
        target: ShellState
        function onLauncherModeChanged() { if (ShellState.overlay === "launcher") root.reset(); }
    }
    // The list arrives after opening: select the wallpaper in use.
    Connections {
        target: Wallpapers
        function onEntriesChanged() {
            if (!root.wallMode || root.query !== "") return;
            grid.currentIndex = Math.max(0, root.results.findIndex(w => w.path === Wallpapers.current));
            grid.positionViewAtIndex(grid.currentIndex, GridView.Contain);
        }
    }

    function deleteCurrent() {
        const row = results[view.currentIndex];
        if (row && row.kind === "clip") Clipboard.remove(row);
    }

    function move(delta) {
        if (view.count === 0) return;
        view.currentIndex = Math.max(0, Math.min(view.count - 1, view.currentIndex + delta));
    }

    width: Math.max(360, Config.launcher.width)
    height: header.height + list.height + footer.height + Theme.hairline * 2
    radius: Theme.radius
    color: Theme.alpha(Theme.color.surface, Math.min(1, Theme.panelOpacity + 0.08))
    border.width: Theme.hairline
    border.color: Theme.color.border
    clip: true

    // Entrance: fade + short rise. Exit runs the same path in reverse.
    // Entrance with depth: rises and grows slightly from its top edge while
    // fading in (opacity leads so the content is readable early).
    opacity: Math.min(1, progress * 1.4)
    scale: 0.94 + 0.06 * progress
    transformOrigin: Item.Top
    transform: Translate { y: (1 - root.progress) * 20 }

    // Rows created within this window after opening cascade in.
    property double openedAt: 0

    // ── Search ─────────────────────────────────────────────────────────────
    Item {
        id: header

        width: parent.width
        height: 52

        Rectangle {
            id: dot
            anchors { left: parent.left; leftMargin: Theme.space.xl + 2; verticalCenter: parent.verticalCenter }
            width: 6; height: 6; radius: 1
            color: Theme.color.accent

            // Pulses on each keystroke: a small "listening" cue.
            SequentialAnimation {
                id: pulse
                NumberAnimation { target: dot; property: "scale"; to: 1.7; duration: Motion.d(60); easing.type: Easing.OutCubic }
                NumberAnimation { target: dot; property: "scale"; to: 1; duration: Motion.d(220); easing.type: Easing.OutCubic }
            }
        }

        TextInput {
            id: input

            anchors {
                left: dot.right; leftMargin: Theme.space.l
                right: count.left; rightMargin: Theme.space.l
                verticalCenter: parent.verticalCenter
            }
            color: Theme.color.text
            selectionColor: Theme.color.borderStrong
            selectedTextColor: Theme.color.text
            font.family: Theme.font.mono
            font.pixelSize: Theme.size.title
            clip: true
            focus: true

            onTextChanged: {
                if (Motion.enabled) pulse.restart();
                root.query = text;
                root.view.currentIndex = 0;
            }

            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier;
                // The wallpaper grid moves by rows on ↑/↓ and by one on ←/→.
                const row = root.wallMode ? grid.columns : 1;
                switch (event.key) {
                case Qt.Key_Escape: root.closeRequested(); break;
                case Qt.Key_Delete: if (event.modifiers & Qt.ShiftModifier) { root.deleteCurrent(); break; } return;
                case Qt.Key_Return:
                case Qt.Key_Enter: root.activateCurrent(); break;
                case Qt.Key_Down: root.move(row); break;
                case Qt.Key_Up: root.move(-row); break;
                case Qt.Key_Right: if (root.wallMode) { root.move(1); break; } return;
                case Qt.Key_Left: if (root.wallMode) { root.move(-1); break; } return;
                case Qt.Key_Tab: root.move(1); break;
                case Qt.Key_Backtab: root.move(-1); break;
                case Qt.Key_PageDown: root.move(root.wallMode ? row * 3 : Config.launcher.visibleRows); break;
                case Qt.Key_PageUp: root.move(root.wallMode ? -row * 3 : -Config.launcher.visibleRows); break;
                case Qt.Key_N: if (ctrl) { root.move(1); break; } return;
                case Qt.Key_P: if (ctrl) { root.move(-1); break; } return;
                case Qt.Key_J: if (ctrl) { root.move(1); break; } return;
                case Qt.Key_K: if (ctrl) { root.move(-1); break; } return;
                default: return;
                }
                event.accepted = true;
            }

            Txt {
                anchors.fill: parent
                visible: input.text === ""
                text: root.clipMode ? "Search clipboard history"
                    : root.wallMode ? "Search wallpapers  ·  ↵ applies, Esc keeps it"
                    : "Search apps, actions  ·  2+2  ·  >command  ·  ?web"
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.label
            }
        }

        Txt {
            id: count
            anchors { right: parent.right; rightMargin: Theme.space.xl; verticalCenter: parent.verticalCenter }
            text: root.clipMode ? (Clipboard.loading ? "LOADING" : list.count + " ITEMS")
                : root.wallMode ? (Wallpapers.loading ? "LOADING" : grid.count + " WALLPAPERS")
                : root.query === "" ? Apps.count + " APPS"
                : root.results.filter(r => r.kind === "app").length + " / " + Apps.count
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.2
        }
    }

    Rectangle {
        anchors.top: header.bottom
        width: parent.width
        height: Theme.hairline
        color: Theme.color.border
    }

    // ── Results ────────────────────────────────────────────────────────────
    ListView {
        id: list

        anchors { top: header.bottom; topMargin: Theme.hairline }
        width: parent.width
        // Fixed height: the card never resizes while typing.
        height: Math.max(3, Config.launcher.visibleRows) * root.rowHeight + Theme.space.s * 2
        topMargin: Theme.space.s
        bottomMargin: Theme.space.s
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        visible: !root.wallMode
        model: root.wallMode ? [] : root.results
        currentIndex: 0
        keyNavigationEnabled: false
        highlightMoveDuration: Motion.hover
        highlightMoveVelocity: -1
        highlightFollowsCurrentItem: true

        // ListView owns the highlight's geometry, so the inset lives inside.
        highlight: Item {
            Rectangle {
                anchors { fill: parent; leftMargin: Theme.space.s; rightMargin: Theme.space.s }
                radius: Theme.radiusSmall
                color: Theme.color.elevated

                Rectangle {
                    anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                    width: 2; height: parent.height - Theme.space.l
                    color: Theme.color.text
                }
            }
        }

        delegate: LauncherRow {
            // Cascade only on open, not on every keystroke.
            enterDelay: Date.now() - root.openedAt < 300 && index < 12 ? index * Motion.stagger + Motion.d(60) : -1
            width: list.width
            selected: ListView.isCurrentItem
            onHovered: list.currentIndex = index
            onActivated: {
                list.currentIndex = index;
                root.activateCurrent();
            }
        }

        Txt {
            anchors.centerIn: parent
            visible: list.count === 0
            text: root.clipMode ? (Clipboard.available ? (root.query === "" ? "CLIPBOARD IS EMPTY" : "NO MATCHES") : "CLIPHIST NOT AVAILABLE")
                : root.query.trim().startsWith(">") ? "TYPE A COMMAND"
                : root.query.trim().startsWith("?") ? (Apps.webSearchOn ? "TYPE A WEB SEARCH" : "WEB SEARCH IS OFF")
                : "NO MATCHES"
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.small
            font.letterSpacing: 1.5
        }
    }

    // ── Wallpapers ─────────────────────────────────────────────────────────
    GridView {
        id: grid

        readonly property int columns: 3
        anchors { top: list.top; left: list.left; right: list.right; bottom: list.bottom
                  leftMargin: Theme.space.s; rightMargin: Theme.space.s }
        topMargin: Theme.space.s
        bottomMargin: Theme.space.s
        visible: root.wallMode
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cellWidth: Math.floor(width / columns)
        cellHeight: Math.round((cellWidth - Theme.space.s * 2) * 9 / 16) + 30
        model: root.wallMode ? root.results : []
        currentIndex: 0
        keyNavigationEnabled: false
        highlightFollowsCurrentItem: true
        highlightMoveDuration: Motion.hover

        delegate: Item {
            id: wp
            required property var modelData
            required property int index
            readonly property bool selected: GridView.isCurrentItem
            readonly property bool isCurrent: modelData.path === Wallpapers.current
            width: grid.cellWidth
            height: grid.cellHeight

            Rectangle {
                id: frame
                x: Theme.space.s; y: Theme.space.s
                width: parent.width - Theme.space.s * 2
                height: Math.round(width * 9 / 16)
                radius: Theme.radiusSmall
                // The "Black" row (no picture) shows as what it is.
                color: wp.modelData.path === "" ? "#000000" : Theme.color.elevated
                border.width: wp.selected ? 2 : Theme.hairline
                border.color: wp.selected ? Theme.color.text : Theme.color.border
                clip: true

                Image {
                    anchors.fill: parent
                    anchors.margins: wp.selected ? 2 : Theme.hairline
                    source: wp.modelData.path === "" ? "" : "file://" + wp.modelData.path
                    // Decoded at thumbnail size, off the UI thread, and kept
                    // in Qt's image cache between openings.
                    sourceSize: Qt.size(320, 180)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.small } }
                }

                // The wallpaper in use: a small accent square, top-right.
                Rectangle {
                    visible: wp.isCurrent
                    anchors { top: parent.top; right: parent.right; margins: 6 }
                    width: 6; height: 6; radius: 1
                    color: Theme.color.accent
                }
            }

            Txt {
                anchors { left: frame.left; right: frame.right; top: frame.bottom; topMargin: 4 }
                text: wp.modelData.name
                elide: Text.ElideMiddle
                font.pixelSize: Theme.size.tiny
                color: wp.selected ? Theme.color.text : Theme.color.textMuted
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: grid.currentIndex = wp.index
                onClicked: { grid.currentIndex = wp.index; root.activateCurrent(); }
            }
        }

        Txt {
            anchors.centerIn: parent
            visible: grid.count === 0 && !Wallpapers.loading
            text: "NO WALLPAPER MATCHES"
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.small
            font.letterSpacing: 1.5
        }
    }

    Rectangle {
        anchors.top: list.bottom
        width: parent.width
        height: Theme.hairline
        color: Theme.color.border
    }

    // ── Hints ──────────────────────────────────────────────────────────────
    Item {
        id: footer

        anchors { top: list.bottom; topMargin: Theme.hairline }
        width: parent.width
        height: 30

        Row {
            anchors { left: parent.left; leftMargin: Theme.space.xl; verticalCenter: parent.verticalCenter }
            spacing: Theme.space.xl

            Repeater {
                model: [["↵", root.actionLabel], ["↑↓", "SELECT"], ["ESC", "CLOSE"]]

                Row {
                    required property var modelData
                    spacing: Theme.space.s

                    Txt {
                        text: parent.modelData[0]
                        color: Theme.color.textSecondary
                        font.pixelSize: Theme.size.tiny
                    }
                    Txt {
                        text: parent.modelData[1]
                        color: Theme.color.textMuted
                        font.pixelSize: Theme.size.tiny
                        font.letterSpacing: 1.2
                    }
                }
            }
        }

        Txt {
            anchors { right: parent.right; rightMargin: Theme.space.xl; verticalCenter: parent.verticalCenter }
            readonly property var current: root.results[root.view.currentIndex] ?? null
            visible: root.wallMode || (root.clipMode ? list.count > 0
                   : current !== null && current.kind === "app" && current.entry.runInTerminal)
            // Where your own pictures go (case kept: it's a path).
            text: root.wallMode ? "ADD YOURS TO " + Wallpapers.folder.replace(Wallpapers.home, "~")
                : root.clipMode ? "\u21E7DEL  DELETE" : "IN TERMINAL"
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.2
        }
    }
}
