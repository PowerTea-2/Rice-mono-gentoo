import QtQuick

// org.kde.ksysguard.sensors Sensor, fed from the scene's mockSensors map.
QtObject {
    enum Status { Unknown, Loading, Ready, Error, Removed }
    property string sensorId
    readonly property var value: mockSensors[sensorId]
    readonly property int status: sensorId === "" ? Sensor.Unknown
        : mockSensors[sensorId] === undefined ? Sensor.Error : Sensor.Ready
    property bool enabled: true
}
