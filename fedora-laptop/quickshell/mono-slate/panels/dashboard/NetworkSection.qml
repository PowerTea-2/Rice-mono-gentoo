import QtQuick
import Quickshell.Networking
import qs.core
import qs.components
import qs.services

// Connection details, throughput graphs, and Wi-Fi when a Wi-Fi device exists.
Column {
    id: root

    spacing: Theme.space.m

    readonly property var dev: NetworkStatus.primary
    readonly property var wifiDevice: {
        for (const d of Networking.devices.values) if (d.type === DeviceType.Wifi) return d;
        return null;
    }

    Card {
        width: parent.width
        title: "CONNECTION"
        trailing: !NetworkStatus.connected ? "OFFLINE" : NetworkStatus.limited ? "LIMITED" : "ONLINE"

        KeyValue { label: "NETWORK"; value: NetworkStatus.label }
        KeyValue { label: "TYPE"; value: NetworkStatus.wired ? "Ethernet" : NetworkStatus.wifi ? "Wi-Fi" : "—" }
        KeyValue { label: "INTERFACE"; value: root.dev ? root.dev.name : "—" }
        KeyValue {
            label: "LINK"
            // Guard on dev itself: during reconnects `wired` can briefly lag it.
            visible: NetworkStatus.wired && root.dev !== null && root.dev.linkSpeed > 0
            value: NetworkStatus.wired && root.dev !== null ? root.dev.linkSpeed + " Mb/s" : ""
        }
        KeyValue {
            label: "SIGNAL"
            visible: NetworkStatus.wifi
            value: Math.round(NetworkStatus.strength * 100) + "%"
        }
        KeyValue { label: "HARDWARE"; visible: value !== ""; value: root.dev ? root.dev.address : "" }
    }

    Card {
        width: parent.width
        title: "THROUGHPUT"
        trailing: NetStats.iface.toUpperCase()

        RateGraph { label: "DOWN"; rate: NetStats.rxRate; history: NetStats.rxHistory; ink: Theme.color.text }
        RateGraph { label: "UP"; rate: NetStats.txRate; history: NetStats.txHistory; ink: Theme.color.textSecondary }
    }

    // Wi-Fi: hidden entirely on machines without a Wi-Fi device.
    Card {
        width: parent.width
        visible: root.wifiDevice !== null
        title: "WI-FI"
        trailing: Networking.wifiEnabled ? "ON" : "OFF"

        Chip {
            implicitHeight: 26
            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
            Txt {
                text: Networking.wifiEnabled ? "TURN OFF" : "TURN ON"
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.2
            }
        }

        Repeater {
            model: root.wifiDevice && Networking.wifiEnabled
                   ? root.wifiDevice.networks.values.slice().sort((a, b) => b.signalStrength - a.signalStrength).slice(0, 12)
                   : []

            Rectangle {
                id: net
                required property var modelData
                // Connecting to unknown secured networks needs a password
                // prompt, which isn't built yet; those rows are informational.
                readonly property bool secured: modelData.security !== WifiSecurityType.Open
                readonly property bool usable: modelData.connected || modelData.known || !secured

                width: parent.width
                height: 30
                radius: Theme.radiusSmall
                color: netMouse.containsMouse && usable ? Theme.color.subtle : "transparent"
                opacity: usable ? 1 : 0.5

                Txt {
                    anchors { left: parent.left; leftMargin: Theme.space.s; right: info.left; rightMargin: Theme.space.m; verticalCenter: parent.verticalCenter }
                    role: "sans"
                    text: net.modelData.name
                    color: net.modelData.connected ? Theme.color.text : Theme.color.textSecondary
                    font.pixelSize: Theme.size.body
                    font.weight: net.modelData.connected ? Font.Medium : Font.Normal
                }

                Txt {
                    id: info
                    anchors { right: parent.right; rightMargin: Theme.space.s; verticalCenter: parent.verticalCenter }
                    text: (net.modelData.stateChanging ? "… " : "")
                          + (net.secured ? Icons.lock + " " : "")
                          + Math.round(net.modelData.signalStrength * 100) + "%"
                    color: Theme.color.textMuted
                    font.pixelSize: Theme.size.tiny
                }

                MouseArea {
                    id: netMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: net.usable && !net.modelData.stateChanging
                    cursorShape: Qt.PointingHandCursor
                    onClicked: net.modelData.connected ? net.modelData.disconnect() : net.modelData.connect()
                }
            }
        }
    }

    component RateGraph: Item {
        id: rg
        property string label
        property real rate
        property var history: []
        property color ink

        width: parent.width
        height: 48

        Graph {
            anchors { fill: parent; topMargin: 16 }
            values: rg.history
            maximum: 0
            capacity: SystemStats.historyLength
            lineColor: rg.ink
            fillOpacity: 0.1
        }
        Txt { text: rg.label; color: Theme.color.textMuted; font.pixelSize: Theme.size.tiny; font.letterSpacing: 1.2 }
        Txt { anchors.right: parent.right; text: NetStats.formatRate(rg.rate); color: rg.ink; font.pixelSize: Theme.size.small }
    }
}
