import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.core

// Island layout, one screen: a full-screen overlay surface that draws the
// bar, the dynamic island and the notification drawer (SurfaceContent), and
// an invisible strip that reserves the bar's space for tiling.
//
// Input: the mask covers only what's drawn (bar strip, island, drawer), so
// the rest of the screen stays click-through. While a panel is open it
// covers everything, and a click outside the panel closes it.
// Over a fullscreen window the surface unmaps unless something transient
// shows, so a fullscreen game keeps direct scanout.
Scope {
    id: root

    required property ShellScreen modelData
    readonly property HyprlandMonitor monitor: Hyprland.monitorFor(modelData)

    // Reserves the bar's height: windows tile below it.
    PanelWindow {
        screen: root.modelData
        anchors { top: true; left: true; right: true }
        implicitHeight: 1
        exclusiveZone: Theme.barHeight
        color: "transparent"
        mask: Region {}

        WlrLayershell.namespace: "mono-slate-bar-zone"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    }

    PanelWindow {
        id: win

        screen: root.modelData
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        visible: !content.fullscreen || content.active

        WlrLayershell.namespace: "mono-slate-surface"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: content.modal ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        mask: Region {
            // Everything, while a panel is open.
            Region {
                width: content.modal ? win.width : 0
                height: content.modal ? win.height : 0
            }
            // Bar strip.
            Region {
                width: content.barVisibleHeight > 0 ? win.width : 0
                height: Math.ceil(content.barVisibleHeight)
            }
            // Island.
            Region {
                x: content.islandRect.x
                y: content.islandRect.y
                width: content.islandShown ? Math.ceil(content.islandRect.width) : 0
                height: content.islandShown ? Math.ceil(content.islandRect.height) : 0
            }
            // Notification drawer.
            Region {
                x: content.drawerRect.x
                y: content.drawerRect.y
                width: content.drawerRect.height > 0.5 ? Math.ceil(content.drawerRect.width) : 0
                height: content.drawerRect.height > 0.5 ? Math.ceil(content.drawerRect.height) : 0
            }
        }

        // Compositor blur behind the drawn shapes only (ext-background-effect).
        BackgroundEffect.blurRegion: Config.appearance.blur ? blur : null
        Region {
            id: blur

            Region {
                width: content.barVisibleHeight > 0 ? win.width : 0
                height: Math.ceil(content.barVisibleHeight)
            }
            Region {
                x: content.islandRect.x
                y: content.islandRect.y
                width: content.islandShown ? Math.ceil(content.islandRect.width) : 0
                height: content.islandShown ? Math.ceil(content.islandRect.height) : 0
                topLeftRadius: content.islandRadius
                topRightRadius: content.islandRadius
                bottomLeftRadius: content.islandBottomRadius
                bottomRightRadius: content.islandBottomRadius
            }
            Region {
                x: content.drawerRect.x
                y: content.drawerRect.y
                width: content.drawerRect.height > 0.5 ? Math.ceil(content.drawerRect.width) : 0
                height: content.drawerRect.height > 0.5 ? Math.ceil(content.drawerRect.height) : 0
                bottomLeftRadius: content.drawerRadius
            }
        }

        SurfaceContent {
            id: content

            anchors.fill: parent
            monitor: root.monitor
            barWindow: win
            screenName: root.modelData.name
            primary: Quickshell.screens.length === 0 || Quickshell.screens[0] === root.modelData
            fullscreen: IslandState.fullscreenOn(root.monitor)
        }
    }
}
