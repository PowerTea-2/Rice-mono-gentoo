import QtQuick
import QtQuick.Window
import qs.core
import qs.panels.settings

// Preview: settings panel. QUERY picks the category.
Window {
    width: 880
    height: 660
    visible: true
    color: "#1c1f24"

    SettingsContent {
        anchors.centerIn: parent
        Component.onCompleted: ShellState.settingsCategory = previewQuery || "appearance"
    }
}
