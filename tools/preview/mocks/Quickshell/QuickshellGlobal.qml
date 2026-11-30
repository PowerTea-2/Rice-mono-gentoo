pragma Singleton
import QtQml
QtObject {
    property var screens: []
    property int processId: 0
    property string shellDir: "/home/user/.config/quickshell/mono-slate"
    property date launchTime: new Date()
    function env(name) { return name === "HOME" ? "/tmp/mono-slate-preview" : ""; }
    function execDetached(cmd) { console.log("[mock] execDetached", JSON.stringify(cmd)); }
    property string clipboardText
    // Preview icons live in tools/preview/icons/<name>.svg.
    function iconPath(n, fallback) { return Qt.resolvedUrl("../../icons/" + n + ".svg"); }
    function reload(hard) {}
    function cachePath(p) { return "/tmp/mono-slate-preview/cache/" + p; }
}
