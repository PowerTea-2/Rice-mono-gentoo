import QtQml
QtObject {
    property int id: 0
    property string name: String(id)
    property bool active: false
    property bool focused: false
    property bool urgent: false
    property bool hasFullscreen: false
    property var monitor: null
    property var lastIpcObject: ({})
    // ObjectModel stand-in: `values` is all anything reads.
    property var toplevels: ({ values: [] })
    function activate() {}
}
