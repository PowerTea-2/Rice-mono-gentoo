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
    readonly property var results: clipMode ? Clipboard.search(query) : Apps.search(query)
    readonly property int rowHeight: 44
    readonly property string actionLabel: {
        const r = results[list.currentIndex];
        return !r ? "OPEN" : r.kind === "calc" || r.kind === "clip" ? "COPY" : r.kind === "command" ? "RUN" : "OPEN";
    }

    signal closeRequested()

    function reset() {
        openedAt = Date.now();
        if (clipMode) Clipboard.refresh();
        input.text = "";
        list.currentIndex = 0;
        list.positionViewAtBeginning();
        input.forceActiveFocus();
    }

    function activateCurrent() {
        const row = results[list.currentIndex];
        if (!row) return;
        if (row.kind === "clip") {
            Clipboard.copy(row);
            root.closeRequested();
        } else if (Apps.activate(row)) {
            root.closeRequested();
        }
    }

    // Switching mode while open (e.g. Super+V over the app launcher).
    onClipModeChanged: {
        input.text = "";
        list.currentIndex = 0;
        if (clipMode) Clipboard.refresh();
    }

    function deleteCurrent() {
        const row = results[list.currentIndex];
        if (row && row.kind === "clip") Clipboard.remove(row);
    }

    function move(delta) {
        if (list.count === 0) return;
        list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + delta));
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
                list.currentIndex = 0;
            }

            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier;
                switch (event.key) {
                case Qt.Key_Escape: root.closeRequested(); break;
                case Qt.Key_Delete: if (event.modifiers & Qt.ShiftModifier) { root.deleteCurrent(); break; } return;
                case Qt.Key_Return:
                case Qt.Key_Enter: root.activateCurrent(); break;
                case Qt.Key_Down: root.move(1); break;
                case Qt.Key_Up: root.move(-1); break;
                case Qt.Key_Tab: root.move(1); break;
                case Qt.Key_Backtab: root.move(-1); break;
                case Qt.Key_PageDown: root.move(Config.launcher.visibleRows); break;
                case Qt.Key_PageUp: root.move(-Config.launcher.visibleRows); break;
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
                text: root.clipMode ? "Search clipboard history" : "Search apps  ·  2+2  ·  >command"
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.label
            }
        }

        Txt {
            id: count
            anchors { right: parent.right; rightMargin: Theme.space.xl; verticalCenter: parent.verticalCenter }
            text: root.clipMode ? (Clipboard.loading ? "LOADING" : list.count + " ITEMS")
                : root.query === "" ? Apps.count + " APPS" : list.count + " / " + Apps.count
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
        model: root.results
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
                : root.query.startsWith(">") ? "TYPE A COMMAND" : "NO MATCHES"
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
            readonly property var current: root.results[list.currentIndex] ?? null
            visible: root.clipMode ? list.count > 0
                   : current !== null && current.kind === "app" && current.entry.runInTerminal
            text: root.clipMode ? "\u21E7DEL  DELETE" : "IN TERMINAL"
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.2
        }
    }
}
