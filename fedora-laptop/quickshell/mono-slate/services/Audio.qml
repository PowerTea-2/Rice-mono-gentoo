pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.core

// Default sink/source through Quickshell's native PipeWire binding.
// No wpctl/pactl subprocesses; WirePlumber stays the policy manager.
Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool ready: Pipewire.ready && sink !== null && sink.ready

    readonly property real volume: ready && sink.audio ? sink.audio.volume : 0
    readonly property bool muted: ready && sink.audio ? sink.audio.muted : false
    readonly property bool sourceMuted: source && source.ready && source.audio ? source.audio.muted : false
    readonly property real sourceVolume: source && source.ready && source.audio ? source.audio.volume : 0

    // Hardware/virtual devices (application streams excluded).
    readonly property var sinks: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var sources: Pipewire.nodes.values.filter(n => n.audio && !n.isSink && !n.isStream)
    // Application playback streams (Stream/Output/Audio). Their volume is
    // only bound while the Audio section is on screen.
    readonly property var streams: Pipewire.nodes.values.filter(n => n.audio && n.isStream && n.isSink)
    readonly property bool trackStreams: ShellState.dashboardOpen && ShellState.dashboardSection === "audio"

    function streamName(n) {
        if (!n) return "";
        const p = n.properties || {};
        return p["application.name"] || n.description || n.nickname || n.name;
    }
    function streamDetail(n) {
        const p = (n && n.properties) || {};
        const media = p["media.name"] || "";
        return media !== streamName(n) ? media : "";
    }
    function setStreamVolume(n, v: real) {
        if (!n || !n.ready || !n.audio) return;
        n.audio.muted = false;
        n.audio.volume = Math.max(0, Math.min(1, v));
    }
    function toggleStreamMute(n) { if (n && n.ready && n.audio) n.audio.muted = !n.audio.muted; }

    // Hard cap matches the existing SwayOSD behaviour of stepping in 5 %
    // increments; values above 100 % are not offered from the UI.
    readonly property real step: 0.05

    function setVolume(v: real) {
        if (!ready || !sink.audio) return;
        sink.audio.muted = false;
        sink.audio.volume = Math.max(0, Math.min(1, v));
    }

    function adjust(delta: real) { setVolume(volume + delta); }

    function toggleMute() {
        if (ready && sink.audio) sink.audio.muted = !sink.audio.muted;
    }

    function setSourceVolume(v: real) {
        if (!source || !source.ready || !source.audio) return;
        source.audio.muted = false;
        source.audio.volume = Math.max(0, Math.min(1, v));
    }

    // WirePlumber persists the choice, same as selecting it in pavucontrol.
    function setDefaultSink(node) { Pipewire.preferredDefaultAudioSink = node; }
    function setDefaultSource(node) { Pipewire.preferredDefaultAudioSource = node; }

    function toggleSourceMute() {
        if (source && source.ready && source.audio) source.audio.muted = !source.audio.muted;
    }

    function nodeName(node) {
        if (!node) return "";
        return node.nickname || node.description || node.name;
    }

    // Binds the default nodes so their audio properties are populated.
    PwObjectTracker {
        objects: [root.sink, root.source].concat(root.trackStreams ? root.streams : [])
    }
}
