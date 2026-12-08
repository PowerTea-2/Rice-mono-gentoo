pragma Singleton
import QtQml
QtObject {
    property bool ready: true
    property PwNode s1: PwNode { description: "Arctis Nova 7 Game"; isSink: true }
    property PwNode s2: PwNode { description: "Family 17h HD Audio Analog Stereo"; isSink: true }
    property PwNode i1: PwNode { description: "HyperX DuoCast Mono"; isSink: false }
    property PwNode i2: PwNode { description: "Arctis Nova 7 Mono"; isSink: false }
    property PwNode a1: PwNode { name: "spotify"; isSink: true; isStream: true; properties: ({ "application.name": "Spotify", "media.name": "Teardrop" }) }
    property PwNode a2: PwNode { name: "firefox"; isSink: true; isStream: true; properties: ({ "application.name": "Firefox", "media.name": "YouTube" }); audio: QtObject { property real volume: 0.8; property bool muted: true } }
    property PwNode defaultAudioSink: s1
    property PwNode defaultAudioSource: i1
    property var preferredDefaultAudioSink
    property var preferredDefaultAudioSource
    property var nodes: ({ values: [s1, s2, i1, i2, a1, a2] })
}
