import QtQml
// Preview stand-in for a Wi-Fi network; connecting succeeds at once, a PSK
// "wrong-password" fails with NoSecrets.
QtObject {
    id: nw
    property string name
    property real signalStrength
    property bool connected: false
    property bool known: false
    property int security: 10
    property bool stateChanging: false
    signal connectionFailed(int reason)
    function connect() { connected = true; }
    function disconnect() { connected = false; }
    function forget() { known = false; }
    function connectWithPsk(psk) {
        if (psk === "wrong-password") connectionFailed(1);
        else { known = true; connected = true; }
    }
}
