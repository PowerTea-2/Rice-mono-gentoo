pragma Singleton
import QtQml
QtObject {
    property int connectivity: 4
    property bool wifiEnabled: true
    property var devices: ({ values: [ wired ] })
    property NetworkDevice wired: NetworkDevice { type: 2; name: "enp37s0"; connected: true }
}
