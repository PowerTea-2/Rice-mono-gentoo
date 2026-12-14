import QtQuick

QtObject {
    property var enabledPlugins: []
    property var model: []
    function populateEnabledPluginsList(list) { enabledPlugins = list; }
}
