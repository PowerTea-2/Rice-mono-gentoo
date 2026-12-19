import QtQml
// Preview stand-in for a UPower device (same properties as Quickshell's).
QtObject {
    property int type: 0
    property bool powerSupply: false
    property real energy: 0
    property real energyCapacity: 0
    property real changeRate: 0
    property real timeToEmpty: 0
    property real timeToFull: 0
    property real percentage: 0
    property bool isPresent: false
    property int state: 0
    property real healthPercentage: 0
    readonly property bool healthSupported: healthPercentage !== 0
    property string iconName: ""
    readonly property bool isLaptopBattery: type === 2 && powerSupply
    property string nativePath: ""
    property string model: ""
    property bool ready: false
}
