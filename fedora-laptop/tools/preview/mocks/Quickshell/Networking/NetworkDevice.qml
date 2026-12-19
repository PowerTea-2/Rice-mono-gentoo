import QtQml
QtObject { property int type; property string name; property bool connected; property int linkSpeed: 1000
    property string address: "00:00:5E:00:53:01"; property var networks: ({ values: [] })
    property bool scannerEnabled: false }
