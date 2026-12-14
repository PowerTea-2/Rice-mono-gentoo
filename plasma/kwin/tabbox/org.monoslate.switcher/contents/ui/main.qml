import QtQuick
import org.kde.plasma.core as PlasmaCore
import org.kde.kwin as KWin

// MONO SLATE window switcher (Alt+Tab). KWin hands over the windows and the
// current index; the look is in Switcher.qml. The window is the Plasma Style
// popup frame, centred on the screen, like the stock switchers.
KWin.TabBoxSwitcher {
    id: tabBox

    Instantiator {
        active: tabBox.visible
        delegate: PlasmaCore.Window {
            visible: true
            flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
            x: tabBox.screenGeometry.x + Math.round((tabBox.screenGeometry.width - width) / 2)
            y: tabBox.screenGeometry.y + Math.round((tabBox.screenGeometry.height - height) / 2)
            width: switcher.width + leftPadding + rightPadding
            height: switcher.height + topPadding + bottomPadding

            Switcher {
                id: switcher

                anchors.centerIn: parent
                focus: true
                model: tabBox.model
                currentIndex: tabBox.currentIndex
                screenGeometry: tabBox.screenGeometry

                onMoved: index => tabBox.currentIndex = index
                onActivated: index => tabBox.model.activate(index)
                onCloseRequested: index => tabBox.model.close(index)
            }

            onSceneGraphError: () => {
                // Left blank on purpose: otherwise QtQuick may abort on a
                // graphics reset.
            }
        }
    }
}
