pragma Singleton
import QtQml
QtObject {
    property var screens: []
    property int processId: 0
    property date launchTime: new Date()
    function env(name) { return name === "HOME" ? "/tmp/mono-slate-preview" : ""; }
    function execDetached(cmd) { console.log("[mock] execDetached", JSON.stringify(cmd)); }
    function iconPath(n) { return ""; }
    function reload(hard) {}
}
