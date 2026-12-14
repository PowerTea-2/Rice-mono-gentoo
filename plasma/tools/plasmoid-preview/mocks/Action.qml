import QtQuick

// PlasmaCore.Action (a QAction).
QtObject {
    component IconGroup: QtObject {
        property string name
        property string source
    }

    property string text
    property bool visible: true
    property bool enabled: true
    property IconGroup icon: IconGroup {}
    signal triggered()
    function trigger() { if (enabled) triggered(); }
}
