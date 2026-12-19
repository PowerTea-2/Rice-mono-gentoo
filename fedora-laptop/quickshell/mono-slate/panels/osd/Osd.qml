import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.core
import qs.services

// On-screen display (classic layout) for volume, microphone mute, Caps Lock,
// backlight, battery and power-profile changes and track changes. Driven by
// the underlying state (PipeWire, MPRIS, UPower), not by key events, so it
// reflects changes from any source; backlight changes show when the shell
// makes them. Suppressed while a shell overlay is open (you're already
// looking at the control) and during startup.
PanelWindow {
    id: win

    property string kind: ""            // see OsdCard
    property real progress: 0
    property bool armed: false          // ignore the initial property settles

    function show(k) {
        // Low and critical battery show regardless (it sits below any panel).
        const warning = k === "battery" && (Battery.event === "low" || Battery.event === "critical");
        if (!armed || (!warning && (!Config.osd.enabled || ShellState.overlay !== ""))) return;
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
    Timer {
        id: hideTimer
        interval: win.kind === "battery" ? (Battery.event === "critical" ? 8000 : 4000)
                : win.kind === "profile" ? 2500 : Config.osd.timeout
        onTriggered: win.progress = 0
    }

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
        target: Brightness
        function onAdjusted(which) { win.show(which === "kbd" ? "kbd" : "brightness"); }
    }

    Connections {
        target: Battery
        function onAlerted(event) { win.show("battery"); }
    }

    Connections {
        target: Profiles
        function onCurrentChanged() { if (Profiles.settled) win.show("profile"); }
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
        width: win.kind === "caps" ? 250 : win.kind === "profile" ? 270 : win.kind === "battery" ? 330 : 300
    }
}
