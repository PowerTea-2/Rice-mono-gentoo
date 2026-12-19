import QtQml
QtObject {
    property int id
    property bool tracked
    property real expireTimeout: -1
    property string appName; property string appIcon; property string summary; property string body
    property string image: ""
    property int urgency: 1
    property var actions: []
    property bool resident  // ("transient" is a reserved QML identifier; the real C++ property reads fine via JS member access)
    property string desktopEntry: ""
    property var hints: ({})
    signal closed(int reason)
    function dismiss() { closed(2); }
    function expire() { closed(1); }
}
