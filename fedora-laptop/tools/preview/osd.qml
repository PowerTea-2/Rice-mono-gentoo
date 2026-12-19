import QtQuick
import QtQuick.Window
import qs.core
import qs.services
import qs.panels.osd

// Preview: the three OSD states.
Window {
    width: 340
    height: 320
    visible: true
    color: "#1c1f24"

    Column {
        anchors.centerIn: parent
        spacing: 12
        OsdCard { kind: "volume" }
        OsdCard { kind: "mic"; Component.onCompleted: Audio.source.audio.muted = true }
        OsdCard { kind: "media" }
        OsdCard { kind: "caps"; Component.onCompleted: Keyboard.states = { "/sys/x::capslock/brightness": true } }
    }
}
