pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

// Connection summary from NetworkManager via Quickshell.Networking (D-Bus).
// Detailed Wi-Fi/Ethernet management lands with the control center.
Singleton {
    id: root

    // First connected device, preferring wired.
    readonly property NetworkDevice primary: {
        const devices = Networking.devices.values;
        let wifi = null;
        for (const d of devices) {
            if (!d.connected) continue;
            if (d.type === DeviceType.Wired) return d;
            if (!wifi && d.type === DeviceType.Wifi) wifi = d;
        }
        return wifi;
    }

    readonly property bool connected: primary !== null
    readonly property bool wired: connected && primary.type === DeviceType.Wired
    readonly property bool wifi: connected && primary.type === DeviceType.Wifi

    // Active Wi-Fi network object (null for wired / disconnected).
    readonly property var activeWifi: {
        if (!wifi) return null;
        for (const n of primary.networks.values)
            if (n.connected) return n;
        return null;
    }

    readonly property string label: {
        if (!connected) return "Offline";
        if (wired) return "Ethernet";
        return activeWifi ? activeWifi.name : primary.name;
    }

    // 0..1, Wi-Fi only.
    readonly property real strength: activeWifi ? activeWifi.signalStrength : 0

    readonly property bool limited: Networking.connectivity === NetworkConnectivity.Limited
                                    || Networking.connectivity === NetworkConnectivity.Portal
}
