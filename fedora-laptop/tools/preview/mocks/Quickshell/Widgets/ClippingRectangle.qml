import QtQuick

// Mock of Quickshell.Widgets ClippingRectangle: clips its children to its
// bounds (square corners; the real one clips to the rounded shape).
Rectangle {
    property bool contentUnderBorder: false
    property bool contentInsideBorder: !contentUnderBorder
    color: "white"
    clip: true
}
