pragma Singleton
import QtQml
QtObject {
    property bool usingLua: true
    property var workspaces: ({ values: [] })
    property var activeToplevel: null
    property QtObject monitor
    function monitorFor(s) { return monitor; }
    function dispatch(r) { console.log("[mock] dispatch", r); }
}
