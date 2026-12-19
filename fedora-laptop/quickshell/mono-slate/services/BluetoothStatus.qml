pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.core

// Bluetooth (BlueZ) for the bar and the dashboard: the default adapter, its
// devices split into paired and nearby, and the actions on them. Scanning
// costs power and radio time, so it stops on its own after a while and when
// the dashboard closes.
//
// Pairing goes through BlueZ directly. Headphones, mice and most keyboards
// pair as "just works"; a device that asks for a PIN needs an agent
// (blueman-applet or bluetoothctl), which the shell doesn't provide.
Singleton {
    id: root

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool available: adapter !== null
    readonly property bool enabled: available && adapter.enabled
    readonly property bool blocked: available && adapter.state === BluetoothAdapterState.Blocked
    readonly property bool busy: available && (adapter.state === BluetoothAdapterState.Enabling
                                               || adapter.state === BluetoothAdapterState.Disabling)
    readonly property bool scanning: enabled && adapter.discovering

    readonly property var devices: available ? adapter.devices.values : []
    readonly property var connected: devices.filter(d => d.connected)
    // Connected first, then by name.
    readonly property var paired: devices.filter(d => d.paired || d.bonded)
        .sort((a, b) => (b.connected - a.connected) || nameOf(a).localeCompare(nameOf(b)))
    // Named devices in range that aren't paired yet (while scanning).
    readonly property var nearby: devices.filter(d => !d.paired && !d.bonded && d.deviceName !== "")
        .sort((a, b) => nameOf(a).localeCompare(nameOf(b)))

    readonly property string label: !available ? "NO ADAPTER"
        : blocked ? "BLOCKED"
        : !enabled ? "OFF"
        : connected.length === 1 ? nameOf(connected[0])
        : connected.length > 1 ? connected.length + " CONNECTED"
        : "ON"

    function nameOf(d): string {
        return d ? (d.name || d.deviceName || d.address || "") : "";
    }

    function setEnabled(on: bool) {
        if (!available || blocked) return;
        adapter.enabled = on;
        if (!on) {
            scanTimer.stop();
            scanOwned = false;
        }
    }
    function toggle() { setEnabled(!enabled); }

    // A scan started here (one started by bluetoothctl is left alone).
    property bool scanOwned: false

    function scan(on: bool) {
        if (!enabled) return;
        adapter.discovering = on;
        scanOwned = on;
        if (on) scanTimer.restart();
        else scanTimer.stop();
    }

    // Click on a device: disconnect, connect, or pair then connect.
    function activate(d) {
        if (!d || !enabled) return;
        if (d.pairing) d.cancelPair();
        else if (d.connected) d.disconnect();
        else if (d.paired || d.bonded) d.connect();
        else {
            d.trusted = true;
            pairing = d;
            d.pair();
        }
    }

    function forget(d) {
        if (d) d.forget();
    }

    // Connect once a pairing started here completes.
    property BluetoothDevice pairing: null
    Connections {
        target: root.pairing
        function onPairedChanged() {
            const d = root.pairing;
            if (d && d.paired) {
                root.pairing = null;
                d.connect();
            }
        }
        function onPairingChanged() {
            const d = root.pairing;
            if (d && !d.pairing && !d.paired) root.pairing = null;
        }
    }

    Timer {
        id: scanTimer
        interval: 30000
        onTriggered: root.scan(false)
    }

    Connections {
        target: ShellState
        function onDashboardOpenChanged() { if (!ShellState.dashboardOpen && root.scanOwned) root.scan(false); }
    }
}
