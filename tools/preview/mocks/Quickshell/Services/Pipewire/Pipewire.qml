pragma Singleton
import QtQml
QtObject {
    property bool ready: true
    property PwNode defaultAudioSink: PwNode { description: "Arctis Nova 7" }
    property PwNode defaultAudioSource: PwNode { description: "HyperX DuoCast" }
}
