pragma Singleton

import QtQuick
import Quickshell
import qs.core
import qs.services

// Shared island state (island layout): transient activity — the volume,
// microphone and Caps Lock levels and track changes, what the bottom OSD
// shows in the classic layout — and the screens things appear on.
// Driven by state (PipeWire, MPRIS, keyboard LEDs), not key events, so a
// change from any source shows. Ignored while a panel is open (you're
// already looking at the control) and during startup.
Singleton {
    id: root

    // "" | "volume" | "mic" | "caps" | "media"
    property string kind: ""
    // Screen it shows on: the focused one when it started ("" = any).
    property string screen: ""
    // Bumped on every show, so a repeat (another volume step) can react.
    property int serial: 0
    // The pointer is on it: hold until it leaves.
    property bool held: false
    property bool armed: false

    readonly property int holdTime: kind === "media" ? 3500 : Math.max(500, Config.osd.timeout)
    readonly property bool holdRunning: hold.running

    function focusedName() {
        const s = ShellState.focusedScreen();
        return s ? s.name : "";
    }

    function show(k: string): bool {
        if (!armed || !Config.osd.enabled || ShellState.overlay !== "") return false;
        if (kind === "") screen = focusedName();
        kind = k;
        serial++;
        if (held) hold.stop();
        else hold.restart();
        return true;
    }

    function clear() {
        hold.stop();
        kind = "";
    }

    onHeldChanged: {
        if (held) hold.stop();
        else if (kind !== "") hold.restart();
    }

    // A panel opening takes the island.
    Connections {
        target: ShellState
        function onOverlayChanged() { if (ShellState.overlay !== "") root.clear(); }
    }

    // Ignore the initial property settles.
    Timer { interval: 1500; running: true; onTriggered: root.armed = true }
    Timer { id: hold; interval: root.holdTime; onTriggered: root.kind = "" }

    Connections {
        target: Audio
        function onVolumeChanged() { root.show("volume"); }
        function onMutedChanged() { root.show("volume"); }
        function onSourceMutedChanged() { root.show("mic"); }
    }

    Connections {
        target: Keyboard
        function onCapsLockChanged() { root.show("caps"); }
    }

    Connections {
        target: Media.player
        ignoreUnknownSignals: true
        function onTrackTitleChanged() { if (Media.player && Media.player.trackTitle !== "") root.show("media"); }
    }

    // ── Notification popups ────────────────────────────────────────────────
    // The drawer that shows them is picked when the first one arrives and
    // stays put while any remain, so a visible stack never jumps screens.
    property string popupScreen: ""
    readonly property bool hasPopups: Notifications.popups.length > 0
    onHasPopupsChanged: if (hasPopups) popupScreen = focusedName()

    // ── Fullscreen ─────────────────────────────────────────────────────────
    // A real fullscreen window (not a maximised one) on the monitor's active
    // workspace. Hyprland's flag covers both; the Wayland toplevel state
    // tells them apart. Without toplevel info, trust Hyprland.
    function fullscreenOn(monitor) {
        const ws = monitor ? monitor.activeWorkspace : null;
        if (!ws || !ws.hasFullscreen) return false;
        const tops = ws.toplevels ? ws.toplevels.values : [];
        let known = false;
        for (const t of tops) {
            if (!t || !t.wayland) continue;
            known = true;
            if (t.wayland.fullscreen) return true;
        }
        return !known;
    }
}
