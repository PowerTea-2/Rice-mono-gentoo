import QtQml
QtObject { property string identifier; property string text; function invoke() { console.log("[mock] invoke", identifier); } }
