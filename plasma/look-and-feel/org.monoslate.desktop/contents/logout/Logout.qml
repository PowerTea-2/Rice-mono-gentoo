import QtQuick
import org.kde.coreaddons as KCoreAddons
import org.kde.plasma.private.sessions
import "../components"
import "timer.js" as AutoTriggerTimer

// MONO SLATE logout screen (ksmserver-logout-greeter), a port of the
// Quickshell session menu: clock header, action tiles, key hints.
//
//   ← →  select      ↵ / Space  run      Esc / C  cancel
//   L lock  E log out  U suspend  H hibernate  R restart  S shut down
//
// Log out, restart and shut down arm on the first press and run on the
// second (within 3 s). When Plasma asks for one action (Shut Down… from the
// launcher, say), only that one and Cancel are shown and it runs by itself
// after 30 s; any key stops the countdown, on every screen.
//
// The greeter sets maysd, sdtype, ShutdownType, spdMethods, canLogout,
// softwareUpdatePending, rebootToFirmwareSetup, isUefi,
// rebootToBootLoaderMenu, rebootToBootLoaderEntry and screenGeometry, and
// connects to the signals below by name.
Item {
    id: root

    signal logoutRequested()
    signal haltRequested()
    signal haltUpdateRequested()
    signal suspendRequested(int spdMethod)
    signal rebootRequested()
    signal rebootRequested2(int opt)
    signal rebootUpdateRequested()
    signal cancelRequested()
    signal lockScreenRequested()
    signal cancelSoftwareUpdateRequested()

    readonly property Tokens tk: Tokens {}

    width: screenGeometry.width
    height: screenGeometry.height

    readonly property bool showAllOptions: sdtype === ShutdownType.ShutdownTypeDefault
    // The action Plasma asked for, when it asked for one.
    readonly property string single: {
        switch (sdtype) {
        case ShutdownType.ShutdownTypeDefault:
            return "";
        case ShutdownType.ShutdownTypeReboot:
            return "reboot";
        case ShutdownType.ShutdownTypeHalt:
            return "shutdown";
        default:
            return "logout";  // ShutdownTypeNone, ShutdownTypeLogout
        }
    }

    function glyph(cp) {
        return String.fromCodePoint(cp);
    }

    // Glyphs: Material Design Icons in Symbols Nerd Font (names as in the
    // shell's Icons.qml); icon-theme names for the fallback.
    readonly property var actions: {
        const all = showAllOptions;
        const updates = softwareUpdatePending;
        const now = all ? "" : " now";
        const list = [
            { id: "lock", label: "Lock", glyph: glyph(0xF0341), icon: "system-lock-screen", key: "L",
              confirm: false, show: all },
            { id: "logout", label: "Log out" + now, glyph: glyph(0xF0343), icon: "system-log-out", key: "E",
              confirm: true, show: canLogout && (all || single === "logout") },
            { id: "suspend", label: "Suspend", glyph: glyph(0xF0904), icon: "system-suspend", key: "U",
              confirm: false, show: all && spdMethods.SuspendState },
            { id: "hibernate", label: "Hibernate", glyph: glyph(0xF0717), icon: "system-suspend-hibernate",
              key: "H", confirm: false, show: all && spdMethods.HibernateState },
            { id: "reboot", label: updates ? "Update + restart" : "Restart" + now,
              glyph: glyph(updates ? 0xF06B0 : 0xF0709), icon: updates ? "system-reboot-update" : "system-reboot",
              key: "R", confirm: true, show: maysd && (all || single === "reboot") },
            // Only with updates waiting: the same without installing them.
            { id: "rebootNoUpdates", label: "Restart" + now, glyph: glyph(0xF0709), icon: "system-reboot",
              key: "", confirm: true, show: maysd && updates && (all || single === "reboot") },
            { id: "shutdown", label: updates ? "Update + shut down" : "Shut down" + now,
              glyph: glyph(0xF0425), icon: updates ? "system-shutdown-update" : "system-shutdown",
              key: "S", confirm: true, show: maysd && (all || single === "shutdown") },
            { id: "shutdownNoUpdates", label: "Shut down" + now, glyph: glyph(0xF0425), icon: "system-shutdown",
              key: "", confirm: true, show: maysd && updates && (all || single === "shutdown") },
            { id: "cancel", label: "Cancel", glyph: glyph(0xF0156), icon: "dialog-cancel", key: "C",
              confirm: false, show: !all },
        ];
        return list.filter(a => a.show);
    }

    property int current: 0
    property string armed: ""

    function run(id) {
        switch (id) {
        case "lock":
            return root.lockScreenRequested();
        case "logout":
            return root.logoutRequested();
        case "suspend":
            return root.suspendRequested(2);
        case "hibernate":
            return root.suspendRequested(4);
        case "reboot":
            return softwareUpdatePending ? root.rebootUpdateRequested() : root.rebootRequested();
        case "rebootNoUpdates":
            return root.rebootRequested();
        case "shutdown":
            return softwareUpdatePending ? root.haltUpdateRequested() : root.haltRequested();
        case "shutdownNoUpdates":
            return root.haltRequested();
        case "cancel":
            return root.cancelRequested();
        }
    }

    function trigger(index) {
        const a = actions[index];
        if (!a) {
            return;
        }
        current = index;
        // Asked-for actions run at once: the choice was already made.
        if (a.confirm && showAllOptions && armed !== a.id) {
            armed = a.id;
            disarm.restart();
            return;
        }
        armed = "";
        run(a.id);
    }

    function move(step) {
        const n = actions.length;
        current = (current + step + n) % n;
        armed = "";
    }

    Timer {
        id: disarm
        interval: 3000
        onTriggered: root.armed = ""
    }

    // ── Countdown (one action asked for) ─────────────────────────────────
    readonly property int timeout: 30
    property int remaining: timeout
    property bool countdownStopped: false
    readonly property bool counting: !showAllOptions && !countdownStopped

    Timer {
        running: root.counting
        repeat: true
        interval: 1000
        onTriggered: {
            root.remaining--;
            if (root.remaining <= 0) {
                root.countdownStopped = true;
                root.run(root.single);
            }
        }
    }

    Component.onCompleted: {
        AutoTriggerTimer.addCancelAutoTriggerCallback(() => {
            root.countdownStopped = true;
        });
        keys.forceActiveFocus();
        enter.start();
        cascade.start();
    }

    // ── Session information ──────────────────────────────────────────────
    KCoreAddons.KUser {
        id: kuser
    }

    SessionsModel {
        id: otherSessions
        includeUnusedSessions: false
        includeOwnSession: false
    }

    property date now: new Date()
    Timer {
        interval: 1000
        repeat: true
        running: true
        onTriggered: root.now = new Date()
    }

    readonly property var notices: {
        const out = [];
        const n = otherSessions.count;
        if (n > 0 && single !== "logout") {
            out.push({ text: (n === 1 ? "1 other user is logged in" : n + " other users are logged in")
                             + "  ·  their unsaved work may be lost", warn: true });
        }
        if (rebootToFirmwareSetup) {
            out.push({ text: isUefi ? "Restarting enters the UEFI firmware setup" : "Restarting enters the firmware setup",
                       warn: false });
        }
        if (rebootToBootLoaderMenu) {
            out.push({ text: "Restarting shows the boot menu", warn: false });
        }
        if (rebootToBootLoaderEntry !== "") {
            out.push({ text: "Restarting starts " + rebootToBootLoaderEntry, warn: false });
        }
        return out;
    }

    // ── Look ─────────────────────────────────────────────────────────────
    // A charcoal scrim over the blurred desktop (the greeter turns on blur),
    // as the shell's session overlay.
    property real progress: 0
    NumberAnimation {
        id: enter
        target: root
        property: "progress"
        from: 0
        to: 1
        duration: root.tk.animPanel
        easing.type: Easing.BezierSpline
        easing.bezierCurve: root.tk.curveEnter
    }

    // Tiles come in one after another, each fading in and rising.
    readonly property int tileDuration: Math.round(260 * tk.speed)
    property real cascadeTime: 0
    NumberAnimation {
        id: cascade
        target: root
        property: "cascadeTime"
        from: 0
        to: root.tileDuration + Math.max(0, root.actions.length - 1) * root.tk.animStagger
        duration: to
    }
    function reveal(index) {
        if (tileDuration <= 0) {
            return 1;
        }
        const p = Math.max(0, Math.min(1, (cascadeTime - index * tk.animStagger) / tileDuration));
        return 1 - Math.pow(1 - p, 3);
    }

    readonly property bool glyphFont: Qt.fontFamilies().some(f => f.toLowerCase().startsWith("symbols nerd font"))

    Rectangle {
        anchors.fill: parent
        color: root.tk.background
        opacity: 0.72 * root.progress
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.cancelRequested()
    }
    // Clicks between the tiles don't cancel (same box as the scaled column).
    MouseArea {
        anchors.centerIn: parent
        width: column.width
        height: column.height
        scale: column.scale
    }

    Item {
        id: keys
        focus: true
        Keys.onPressed: event => {
            AutoTriggerTimer.cancelAutoTrigger();
            const k = event.key;
            if (k === Qt.Key_Escape || k === Qt.Key_C) {
                root.cancelRequested();
            } else if (k === Qt.Key_Left || k === Qt.Key_Backtab) {
                root.move(-1);
            } else if (k === Qt.Key_Right || k === Qt.Key_Tab) {
                root.move(1);
            } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
                root.trigger(root.current);
            } else {
                const letter = event.text.toUpperCase();
                const i = root.actions.findIndex(a => a.key !== "" && a.key === letter);
                if (i < 0) {
                    return;
                }
                root.trigger(i);
            }
            event.accepted = true;
        }
    }

    Column {
        id: column
        anchors.centerIn: parent
        spacing: root.tk.spaceXXL
        opacity: Math.min(1, root.progress * 1.4)
        scale: (0.96 + 0.04 * root.progress) * Math.min(1, (root.width - 2 * root.tk.spaceXXL) / Math.max(1, width))

        // ── Header ───────────────────────────────────────────────────────
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.tk.spaceS

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(root.now, "HH:mm")
                color: root.tk.text
                font.family: root.tk.display
                font.pixelSize: root.tk.hero + 16
                font.weight: Font.Bold
                renderType: Text.NativeRendering
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: (kuser.host + "  ·  " + kuser.loginName).toUpperCase()
                color: root.tk.textSecondary
                font.family: root.tk.mono
                font.pixelSize: root.tk.small
                font.letterSpacing: 1.6
                renderType: Text.NativeRendering
            }
        }

        // ── Notices: other sessions, where a restart goes ────────────────
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.tk.spaceS
            visible: root.notices.length > 0

            Repeater {
                model: root.notices

                Text {
                    required property var modelData
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: modelData.text.toUpperCase()
                    color: modelData.warn ? root.tk.warning : root.tk.textSecondary
                    font.family: root.tk.mono
                    font.pixelSize: root.tk.tiny
                    font.letterSpacing: 1.4
                    renderType: Text.NativeRendering
                }
            }
        }

        // ── Tiles ────────────────────────────────────────────────────────
        Row {
            id: tiles
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.tk.spaceL

            Repeater {
                model: root.actions

                Tile {
                    required property var modelData
                    required property int index

                    action: modelData
                    selected: root.current === index
                    armed: root.armed === modelData.id
                    glyphFont: root.glyphFont
                    reveal: root.reveal(index)
                    onHovered: {
                        if (root.current !== index) {
                            root.current = index;
                            root.armed = "";
                        }
                    }
                    onClicked: root.trigger(index)
                }
            }
        }

        // ── Countdown or key hints ───────────────────────────────────────
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.tk.spaceM

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.counting
                text: {
                    const s = root.remaining + " S";
                    switch (root.single) {
                    case "reboot":
                        return (softwareUpdatePending ? "INSTALLING UPDATES, RESTARTING IN " : "RESTARTING IN ") + s;
                    case "shutdown":
                        return (softwareUpdatePending ? "INSTALLING UPDATES, SHUTTING DOWN IN " : "SHUTTING DOWN IN ") + s;
                    default:
                        return "LOGGING OUT IN " + s;
                    }
                }
                color: root.tk.text
                font.family: root.tk.mono
                font.pixelSize: root.tk.small
                font.letterSpacing: 1.6
                renderType: Text.NativeRendering
            }

            // One dot per second left; the last five turn red.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.counting
                spacing: 4

                Repeater {
                    model: root.timeout

                    Rectangle {
                        required property int index
                        readonly property bool pending: index < root.remaining
                        width: 4
                        height: 4
                        radius: 2
                        color: !pending ? root.tk.border : root.remaining <= 5 ? root.tk.accent : root.tk.text
                        Behavior on color { ColorAnimation { duration: root.tk.animSmall } }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: {
                    if (root.counting) {
                        return "ANY KEY STOPS THE TIMER    ESC  CANCEL";
                    }
                    if (root.armed !== "") {
                        const a = root.actions.find(x => x.id === root.armed);
                        return "PRESS AGAIN TO " + (a ? a.label.toUpperCase() : "");
                    }
                    const letters = root.actions.filter(a => a.key !== "" && a.id !== "cancel")
                                                .map(a => a.key).join(" ");
                    return "← →  SELECT    ↵  RUN    " + letters + "  SHORTCUTS    ESC  CANCEL";
                }
                color: root.armed !== "" && !root.counting ? root.tk.text : root.tk.textMuted
                font.family: root.tk.mono
                font.pixelSize: root.tk.tiny
                font.letterSpacing: 1.4
                renderType: Text.NativeRendering
            }
        }
    }
}
