import QtQuick

// org.kde.plasma.clock Clock, frozen at the time the scene sets.
QtObject {
    property date dateTime: mockNow
    property bool valid: true
    property bool trackSeconds: false
}
