import QtQuick
import Quickshell.Bluetooth
import Quickshell.Networking
import qs.core
import qs.components
import qs.services

// Connection details, throughput graphs, Wi-Fi when a Wi-Fi device exists and
// Bluetooth when an adapter does.
Column {
    id: root

    spacing: Theme.space.m

    readonly property var dev: NetworkStatus.primary
    readonly property var wifiDevice: {
        for (const d of Networking.devices.values) if (d.type === DeviceType.Wifi) return d;
        return null;
    }

    // The Wi-Fi network waiting for its password, and why the last try failed.
    property var pskNetwork: null
    property string pskError: ""
    // The password field let go of the keyboard: the dashboard takes it back.
    signal focusReleased()

    function askPassword(network) {
        pskError = "";
        pskNetwork = pskNetwork === network ? null : network;
        if (pskNetwork === null) focusReleased();
    }

    function closePassword() {
        pskNetwork = null;
        pskError = "";
        focusReleased();
    }

    // Scan while the list is on screen (NetworkManager scans rarely otherwise).
    Binding {
        when: root.wifiDevice !== null
        target: root.wifiDevice
        property: "scannerEnabled"
        value: root.visible && ShellState.dashboardOpen && Networking.wifiEnabled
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
            WifiRow { section: root }
        }
    }

    // ── Bluetooth ──────────────────────────────────────────────────────────
    Card {
        width: parent.width
        visible: BluetoothStatus.available
        title: "BLUETOOTH"
        trailing: BluetoothStatus.label.toUpperCase()

        Row {
            spacing: Theme.space.s

            Chip {
                implicitHeight: 26
                interactive: !BluetoothStatus.blocked && !BluetoothStatus.busy
                onClicked: BluetoothStatus.toggle()
                Txt {
                    text: BluetoothStatus.blocked ? "BLOCKED (RFKILL)" : BluetoothStatus.enabled ? "TURN OFF" : "TURN ON"
                    font.pixelSize: Theme.size.tiny
                    font.letterSpacing: 1.2
                }
            }

            Chip {
                implicitHeight: 26
                visible: BluetoothStatus.enabled
                highlighted: BluetoothStatus.scanning
                onClicked: BluetoothStatus.scan(!BluetoothStatus.scanning)
                Glyph {
                    text: Icons.refresh
                    color: BluetoothStatus.scanning ? Theme.color.accent : Theme.color.textSecondary
                    RotationAnimation on rotation {
                        running: BluetoothStatus.scanning && Motion.enabled
                        loops: Animation.Infinite
                        from: 0; to: 360
                        duration: 1400
                    }
                }
                Txt {
                    text: BluetoothStatus.scanning ? "SCANNING" : "ADD DEVICE"
                    font.pixelSize: Theme.size.tiny
                    font.letterSpacing: 1.2
                }
            }
        }

        Repeater {
            model: BluetoothStatus.enabled ? BluetoothStatus.paired : []
            DeviceRow {}
        }

        Txt {
            visible: BluetoothStatus.enabled && BluetoothStatus.paired.length === 0 && !BluetoothStatus.scanning
            text: "No paired devices"
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.small
        }

        Txt {
            visible: BluetoothStatus.scanning
            topPadding: Theme.space.s
            text: BluetoothStatus.nearby.length > 0 ? "NEARBY" : "LOOKING FOR DEVICES…"
            color: Theme.color.textMuted
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.4
        }

        Repeater {
            model: BluetoothStatus.scanning ? BluetoothStatus.nearby.slice(0, 8) : []
            DeviceRow {}
        }
    }

    // One Wi-Fi network. Click connects or disconnects; an unknown WPA/WPA3
    // personal network asks for its password inline first. Enterprise (EAP)
    // networks need settings this doesn't collect, so they're shown only.
    // (Inline components can't rely on this file's ids: the section comes in.)
    component WifiRow: Column {
        id: net
        required property var modelData
        property var section
        readonly property var nw: modelData
        readonly property bool secured: nw.security !== WifiSecurityType.Open
        readonly property bool pskType: nw.security === WifiSecurityType.WpaPsk
                                        || nw.security === WifiSecurityType.Wpa2Psk
                                        || nw.security === WifiSecurityType.Sae
        readonly property bool usable: nw.connected || nw.known || !secured || pskType
        readonly property bool asking: net.section.pskNetwork === nw

        width: parent ? parent.width : 0
        spacing: 2

        Rectangle {
            width: parent.width
            height: 30
            radius: Theme.radiusSmall
            color: (netMouse.containsMouse && net.usable) || net.asking ? Theme.color.subtle : "transparent"
            opacity: net.usable ? 1 : 0.5

            Txt {
                anchors { left: parent.left; leftMargin: Theme.space.s; right: info.left; rightMargin: Theme.space.m; verticalCenter: parent.verticalCenter }
                role: "sans"
                elide: Text.ElideRight
                text: net.nw.name
                color: net.nw.connected ? Theme.color.text : Theme.color.textSecondary
                font.pixelSize: Theme.size.body
                font.weight: net.nw.connected ? Font.Medium : Font.Normal
            }

            Txt {
                id: info
                anchors { right: parent.right; rightMargin: Theme.space.s; verticalCenter: parent.verticalCenter }
                text: (net.nw.stateChanging ? "… " : "")
                      + (net.secured ? Icons.lock + " " : "")
                      + Math.round(net.nw.signalStrength * 100) + "%"
                color: Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
            }

            MouseArea {
                id: netMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: net.usable && !net.nw.stateChanging
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (net.nw.connected) net.nw.disconnect();
                    else if (net.nw.known || !net.secured) net.nw.connect();
                    else net.section.askPassword(net.nw);
                }
            }
        }

        // Password, inline under the network.
        Rectangle {
            width: parent.width
            height: 32
            visible: net.asking
            radius: Theme.radiusSmall
            color: Theme.color.background
            border.width: Theme.hairline
            border.color: net.section.pskError !== "" ? Theme.color.accent : Theme.color.borderStrong

            TextInput {
                id: psk
                anchors { left: parent.left; leftMargin: Theme.space.m; right: reveal.left; rightMargin: Theme.space.s; verticalCenter: parent.verticalCenter }
                echoMode: reveal.shown ? TextInput.Normal : TextInput.Password
                passwordCharacter: "\u2022"
                color: Theme.color.text
                selectionColor: Theme.color.borderStrong
                selectedTextColor: Theme.color.text
                font.family: Theme.font.mono
                font.pixelSize: Theme.size.body
                maximumLength: 63
                clip: true
                // WPA passwords are 8-63 characters.
                readonly property bool valid: text.length >= 8

                onVisibleChanged: {
                    if (!visible) return;
                    text = "";
                    forceActiveFocus();
                }
                onTextChanged: net.section.pskError = ""

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        if (valid) net.nw.connectWithPsk(text);
                        else net.section.pskError = "AT LEAST 8 CHARACTERS";
                    } else if (event.key === Qt.Key_Escape) {
                        net.section.closePassword();
                    } else {
                        return;
                    }
                    event.accepted = true;
                }

                Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: psk.text === ""
                    text: "PASSWORD  ·  ENTER TO JOIN"
                    color: Theme.color.textDisabled
                    font.pixelSize: Theme.size.tiny
                    font.letterSpacing: 1.2
                }
            }

            Chip {
                id: reveal
                property bool shown: false
                anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter }
                implicitHeight: 26
                onClicked: shown = !shown
                Txt {
                    text: reveal.shown ? "HIDE" : "SHOW"
                    color: Theme.color.textSecondary
                    font.pixelSize: Theme.size.tiny
                    font.letterSpacing: 1.2
                }
            }
        }

        Txt {
            visible: net.asking && net.section.pskError !== ""
            leftPadding: Theme.space.s
            text: net.section.pskError
            color: Theme.color.accent
            font.pixelSize: Theme.size.tiny
            font.letterSpacing: 1.2
        }

        Connections {
            target: net.nw
            ignoreUnknownSignals: true
            function onConnectionFailed(reason) {
                if (net.asking) net.section.pskError = reason === ConnectionFailReason.NoSecrets ? "WRONG PASSWORD" : "COULD NOT CONNECT";
            }
            function onConnectedChanged() {
                if (net.nw.connected && net.asking) net.section.closePassword();
            }
        }
    }

    // One Bluetooth device: click connects, disconnects or pairs; the ×
    // (paired, on hover) forgets it.
    component DeviceRow: Rectangle {
        id: row
        required property var modelData
        readonly property var dev: modelData
        readonly property bool known: dev.paired || dev.bonded
        readonly property string status: dev.pairing ? "PAIRING…"
            : dev.state === BluetoothDeviceState.Connecting ? "CONNECTING…"
            : dev.state === BluetoothDeviceState.Disconnecting ? "DISCONNECTING…"
            : dev.connected ? (dev.batteryAvailable ? Math.round(dev.battery * 100) + "%" : "CONNECTED")
            : known ? "" : "PAIR"

        width: parent ? parent.width : 0
        height: 30
        radius: Theme.radiusSmall
        color: rowMouse.containsMouse || forgetChip.hovered ? Theme.color.subtle : "transparent"

        Glyph {
            id: devGlyph
            anchors { left: parent.left; leftMargin: Theme.space.s; verticalCenter: parent.verticalCenter }
            width: 18
            text: Icons.device(row.dev.icon)
            color: row.dev.connected ? Theme.color.text : Theme.color.textMuted
        }

        Txt {
            anchors { left: devGlyph.right; leftMargin: Theme.space.m; right: devInfo.left; rightMargin: Theme.space.m; verticalCenter: parent.verticalCenter }
            role: "sans"
            elide: Text.ElideRight
            text: BluetoothStatus.nameOf(row.dev)
            color: row.dev.connected ? Theme.color.text : Theme.color.textSecondary
            font.pixelSize: Theme.size.body
            font.weight: row.dev.connected ? Font.Medium : Font.Normal
        }

        Row {
            id: devInfo
            anchors { right: parent.right; rightMargin: Theme.space.s; verticalCenter: parent.verticalCenter }
            spacing: Theme.space.s

            Txt {
                anchors.verticalCenter: parent.verticalCenter
                visible: text !== ""
                text: row.status
                color: row.dev.connected ? Theme.color.textSecondary : Theme.color.textMuted
                font.pixelSize: Theme.size.tiny
                font.letterSpacing: 1.2
            }

            Chip {
                id: forgetChip
                anchors.verticalCenter: parent.verticalCenter
                // Stays while the pointer is on it (the row's area is underneath).
                visible: row.known && !row.dev.connected && (rowMouse.containsMouse || forgetChip.hovered)
                implicitHeight: 22
                padding: Theme.space.s
                onClicked: BluetoothStatus.forget(row.dev)
                Glyph { text: Icons.close; color: Theme.color.textMuted }
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            z: -1
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: BluetoothStatus.activate(row.dev)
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
