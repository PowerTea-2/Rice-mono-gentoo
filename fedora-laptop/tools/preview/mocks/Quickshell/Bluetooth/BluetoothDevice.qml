import QtQml
// Preview stand-in for a BlueZ device; the actions complete at once.
QtObject {
    id: dev
    property string address: ""
    property string name: deviceName
    property string deviceName: ""
    property string icon: ""
    property bool connected: false
    property int state: connected ? 1 : 0
    property bool paired: false
    property bool bonded: false
    property bool pairing: false
    property bool trusted: false
    property bool blocked: false
    property bool wakeAllowed: false
    property bool batteryAvailable: false
    property real battery: 0
    property QtObject adapter: null
    property string dbusPath: ""

    function connect() { connected = true; }
    function disconnect() { connected = false; }
    function pair() { paired = true; }
    function cancelPair() { pairing = false; }
    function forget() { connected = false; paired = false; bonded = false; }
}
