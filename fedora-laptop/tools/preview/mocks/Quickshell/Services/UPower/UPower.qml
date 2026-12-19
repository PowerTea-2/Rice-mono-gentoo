pragma Singleton
import QtQml
import MonoSlatePreview
// Preview stand-in for UPower: one laptop battery, discharging. The display
// device mirrors it, as UPower's aggregate does for a single battery.
// `onBattery` (true) comes from UPowerBase in render.py.
UPowerBase {
    id: root

    readonly property UPowerDevice battery: UPowerDevice {
        type: 2
        powerSupply: true
        isPresent: true
        ready: true
        percentage: 0.64
        state: 2
        timeToEmpty: 9000
        timeToFull: 0
        changeRate: 7.8
        energy: 37.1
        energyCapacity: 58
        healthPercentage: 92
        nativePath: "BAT0"
        model: "BAT0"
    }

    readonly property UPowerDevice displayDevice: UPowerDevice {
        type: 2
        powerSupply: true
        isPresent: true
        ready: true
        percentage: root.battery.percentage
        state: root.battery.state
        timeToEmpty: root.battery.timeToEmpty
        timeToFull: root.battery.timeToFull
        changeRate: root.battery.changeRate
        energy: root.battery.energy
        energyCapacity: root.battery.energyCapacity
    }

    readonly property QtObject devices: QtObject {
        property var values: [root.battery]
    }
}
