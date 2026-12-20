pragma Singleton
import QtQml
QtObject {
    property bool usingLua: true
    property var workspaces: ({ values: [] })
    property var toplevels: ({ values: [] })
    property var activeToplevel: null
    property QtObject monitor
    readonly property QtObject focusedMonitor: monitor
    // One built-in panel, shaped like `hyprctl monitors -j` (sample values).
    property var monitors: ({ values: [{ name: "eDP-1", lastIpcObject: {
        name: "eDP-1", make: "Built-in", model: "OLED panel", description: "Built-in OLED panel",
        width: 2880, height: 1800, refreshRate: 120.0, x: 0, y: 0, scale: 1.75, vrr: true, focused: true,
        currentFormat: "XRGB8888", physicalWidth: 302, physicalHeight: 189,
        hardwareDetails: { hdr: true, bt2020: false, vrrCapable: true } } }] })
    function monitorFor(s) { return monitor; }
    function refreshMonitors() {}
    function refreshWorkspaces() {}
    // Logic checks count these.
    property int toplevelRefreshes: 0
    function refreshToplevels() { toplevelRefreshes++; }
    signal rawEvent(var event)
    // Every dispatch, in order, for logic checks.
    property var dispatched: []
    function dispatch(r) {
        dispatched = dispatched.concat([r]);
        console.log("[mock] dispatch", r);
    }
}
