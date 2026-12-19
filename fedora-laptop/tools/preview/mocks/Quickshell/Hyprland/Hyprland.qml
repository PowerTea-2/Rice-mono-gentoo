pragma Singleton
import QtQml
QtObject {
    property bool usingLua: true
    property var workspaces: ({ values: [] })
    property var activeToplevel: null
    property QtObject monitor
    // One monitor, as reported by `hyprctl monitors -j` in the system audit.
    property var monitors: ({ values: [{ name: "HDMI-A-1", lastIpcObject: {
        name: "HDMI-A-1", make: "LG Electronics", model: "LG ULTRAGEAR", description: "LG Electronics LG ULTRAGEAR",
        width: 1920, height: 1080, refreshRate: 179.961, x: 0, y: 0, scale: 1, vrr: false, focused: true,
        currentFormat: "XRGB8888", physicalWidth: 530, physicalHeight: 300,
        hardwareDetails: { hdr: true, bt2020: true, vrrCapable: true } } }] })
    function monitorFor(s) { return monitor; }
    function refreshMonitors() {}
    signal rawEvent(var event)
    function dispatch(r) { console.log("[mock] dispatch", r); }
}
