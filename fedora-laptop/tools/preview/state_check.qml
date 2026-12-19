import QtQuick
import QtQuick.Window
import qs.core

// Regression check: shell singletons must resolve even alongside QtQuick
// imports (QtQuick has its own `State` type, which shadowed ours once).
Window {
    width: 10; height: 10; visible: true
    Component.onCompleted: {
        ShellState.toggleOverlay("launcher");
        if (ShellState.overlay !== "launcher") throw new Error("toggleOverlay did not open");
        ShellState.closeOverlay();
        if (ShellState.overlay !== "") throw new Error("closeOverlay did not close");
        console.log("state_check OK");
    }
}
