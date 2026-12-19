pragma Singleton
import QtQml
// Preview stand-in for the power-profiles-daemon client.
QtObject {
    property int profile: 1
    property bool hasPerformanceProfile: true
    property int degradationReason: 0
    property var holds: []
}
