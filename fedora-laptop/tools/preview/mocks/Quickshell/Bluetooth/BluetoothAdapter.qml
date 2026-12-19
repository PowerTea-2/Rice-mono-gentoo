import QtQml
// Preview stand-in for a BlueZ adapter.
QtObject {
    property string name: "hci0"
    property bool enabled: true
    property int state: enabled ? 1 : 0
    property bool discoverable: false
    property int discoverableTimeout: 180
    property bool discovering: false
    property bool pairable: false
    property int pairableTimeout: 0
    property QtObject devices: QtObject { property var values: [] }
    property string adapterId: "hci0"
    property string dbusPath: "/org/bluez/hci0"
}
