import QtQml
QtObject {
    property string name; property string nickname; property string description
    property bool ready: true
    property bool isSink: true
    property bool isStream: false
    property var properties: ({})
    property QtObject audio: QtObject { property real volume: 0.42; property bool muted: false }
}
