import QtQml
QtObject { property string identifier; property string text; property int invoked: 0
           function invoke() { invoked++; console.log("[mock] invoke", identifier); } }
