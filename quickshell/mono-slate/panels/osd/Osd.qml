import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services

// On-screen display for volume, microphone mute and track changes.
// Driven by the underlying state (PipeWire, MPRIS), not by key events, so it
// reflects changes from any source. Suppressed while a shell overlay is open
// (you're already looking at the control) and during startup.
PanelWindow {
    id: win

    property string kind: ""            // "volume" | "mic" | "media"
    property real progress: 0
    property bool armed: false          // ignore the initial property settles

    function show(k) {
        if (!armed || !Config.osd.enabled || ShellState.overlay !== "") return;
        kind = k;
        if (!visible) screen = ShellState.focusedScreen();
        progress = 1;
        hideTimer.restart();
    }

    visible: progress > 0
    anchors.bottom: true
    margins.bottom: Config.osd.bottomMargin
    exclusionMode: ExclusionMode.Ignore
    implicitWidth: card.width
    implicitHeight: card.height
    color: "transparent"

    WlrLayershell.namespace: "mono-slate-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    BackgroundEffect.blurRegion: Config.appearance.blur && win.visible ? blurRegion : null
    Region { id: blurRegion; item: card; radius: Theme.radius }
    // Never intercept the pointer.
    mask: Region {}

    Behavior on progress {
        NumberAnimation {
            duration: win.progress > 0.5 ? Motion.dismiss : Motion.small
            easing.type: Easing.OutCubic
        }
    }

    Timer { interval: 1500; running: true; onTriggered: win.armed = true }
    Timer { id: hideTimer; interval: Config.osd.timeout; onTriggered: win.progress = 0 }

    Connections {
        target: Audio
        function onVolumeChanged() { win.show("volume"); }
        function onMutedChanged() { win.show("volume"); }
        function onSourceMutedChanged() { win.show("mic"); }
    }

    Connections {
        target: Keyboard
        function onCapsLockChanged() { win.show("caps"); }
    }

    Connections {
        target: Media.player
        ignoreUnknownSignals: true
        function onTrackTitleChanged() { if (Media.player && Media.player.trackTitle !== "") win.show("media"); }
    }

    OsdCard {
        id: card
        kind: win.kind
        progress: win.progress
    }
}
