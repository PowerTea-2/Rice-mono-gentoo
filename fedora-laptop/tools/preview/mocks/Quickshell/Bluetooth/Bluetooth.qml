pragma Singleton
import QtQml
// Preview stand-in for Quickshell.Bluetooth: one adapter with a connected
// headset, a paired mouse, and two unpaired devices in range.
QtObject {
    id: root

    readonly property BluetoothDevice headphones: BluetoothDevice {
        address: "00:00:00:00:00:01"; deviceName: "Studio Headphones"; icon: "audio-headphones"
        paired: true; bonded: true; trusted: true; connected: true
        batteryAvailable: true; battery: 0.8
    }
    readonly property BluetoothDevice mouse: BluetoothDevice {
        address: "00:00:00:00:00:02"; deviceName: "Travel Mouse"; icon: "input-mouse"
        paired: true; bonded: true; trusted: true
    }
    readonly property BluetoothDevice speaker: BluetoothDevice {
        address: "00:00:00:00:00:03"; deviceName: "Desk Speaker"; icon: "audio-card"
    }
    readonly property BluetoothDevice phone: BluetoothDevice {
        address: "00:00:00:00:00:04"; deviceName: "Phone"; icon: "phone"
    }

    readonly property BluetoothAdapter defaultAdapter: BluetoothAdapter {
        devices: QtObject { property var values: [root.headphones, root.mouse, root.speaker, root.phone] }
    }
    readonly property QtObject adapters: QtObject { property var values: [root.defaultAdapter] }
    readonly property QtObject devices: QtObject { property var values: root.defaultAdapter.devices.values }
}
