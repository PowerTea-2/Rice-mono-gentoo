pragma Singleton
import QtQuick

QtObject {
    property var opened: []
    function openSystemSettings(name) { opened = opened.concat([name]); }
}
