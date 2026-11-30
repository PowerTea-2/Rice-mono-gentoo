import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.core
import qs.components

// StatusNotifierItem tray. Left click activates (or opens the menu for
// menu-only items), right click opens the item's menu, scroll forwards.
Row {
    id: root

    required property var barWindow

    spacing: 0

    Repeater {
        model: SystemTray.items

        Chip {
            id: chip

            required property SystemTrayItem modelData

            padding: Theme.space.s + 1

            onClicked: {
                if (modelData.onlyMenu && modelData.hasMenu) openMenu();
                else modelData.activate();
            }
            onRightClicked: if (modelData.hasMenu) openMenu()
            onMiddleClicked: modelData.secondaryActivate()
            onScrolled: delta => modelData.scroll(delta * 120, false)

            function openMenu() {
                const p = chip.mapToItem(null, 0, chip.height);
                modelData.display(root.barWindow, Math.round(p.x), Math.round(p.y) + Theme.space.s);
            }

            IconImage {
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 16
                source: chip.modelData.icon
                // Synchronous on purpose: Quickshell's icon provider is a
                // main-thread pixmap provider and must not run on Qt's loader thread.
                // Slightly recessed until hovered so icons don't dominate the bar.
                opacity: chip.hovered ? 1.0 : 0.85
            }
        }
    }
}
