import QtQml
QtObject {
    property int id: 0
    property string name
    property string description
    // Position (layout pixels) and mode (pixels), as Hyprland reports them.
    property int x: 0
    property int y: 0
    property int width: 2880
    property int height: 1800
    property real scale: 1.75
    property bool focused: true
    property var lastIpcObject: ({})
    property var activeWorkspace
}
