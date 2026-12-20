import QtQml
QtObject {
    property string address
    property string title
    property bool activated: false
    property bool urgent: false
    // `hyprctl clients -j` shape: class, at, size, hidden, mapped, …
    property var lastIpcObject: ({})
    property var workspace: null
    property var monitor: null
    // Quickshell.Wayland Toplevel stand-in (the mock ScreencopyView reads appId).
    property var wayland: null
}
