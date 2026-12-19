pragma Singleton
import QtQml
// Preview stand-in: a laptop on Wi-Fi.
QtObject {
    id: root
    property int connectivity: 4
    property bool wifiEnabled: true
    property var devices: ({ values: [ wifi ] })
    property NetworkDevice wifi: NetworkDevice {
        type: 1; name: "wlp1s0"; connected: true; linkSpeed: 0
        networks: ({ values: [home, guest, cafe, neighbour] })
    }
    property WifiNetwork home: WifiNetwork { name: "Home"; signalStrength: 0.78; connected: true; known: true; security: 3 }
    property WifiNetwork guest: WifiNetwork { name: "Home Guest"; signalStrength: 0.64; security: 3 }
    property WifiNetwork cafe: WifiNetwork { name: "Cafe"; signalStrength: 0.41; security: 10 }
    property WifiNetwork neighbour: WifiNetwork { name: "Neighbour"; signalStrength: 0.22; security: 2 }
}
