pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.workspace.calendar as PlasmaCalendar
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils

// Week options and calendar add-ons; the same page as the stock clock's.
KCMUtils.ScrollViewKCM {
    id: page

    signal configurationChanged()

    property alias cfg_showWeekNumbers: showWeekNumbers.checked
    property int cfg_firstDayOfWeek
    property bool cfg_showWeekNumbersDefault
    property int cfg_firstDayOfWeekDefault
    property bool unsavedChanges: false

    extraFooterTopPadding: true

    // Add-ons are saved here rather than through a cfg_ property: the list is
    // edited in the plugin model.
    function saveConfig() {
        Plasmoid.configuration.enabledCalendarPlugins = eventPluginsManager.enabledPlugins;
        Plasmoid.configuration.writeConfig();
        unsavedChanges = false;
    }

    function checkUnsavedChanges() {
        const saved = Plasmoid.configuration.enabledCalendarPlugins;
        const now = eventPluginsManager.enabledPlugins;
        unsavedChanges = !(saved.every(p => now.includes(p)) && now.every(p => saved.includes(p)));
    }

    header: Kirigami.FormLayout {
        PlasmaCalendar.EventPluginsManager {
            id: eventPluginsManager
            Component.onCompleted: populateEnabledPluginsList(Plasmoid.configuration.enabledCalendarPlugins)
        }

        QQC2.CheckBox {
            id: showWeekNumbers
            Kirigami.FormData.label: i18nc("@option:check formdata label", "General:")
            text: i18nc("@option:check", "Show week numbers")
        }

        QQC2.ComboBox {
            Kirigami.FormData.label: i18nc("@label:listbox", "First day of week:")
            Layout.fillWidth: true
            textRole: "text"
            model: [-1, 0, 1, 5, 6].map(day => ({
                day,
                text: day === -1 ? i18nc("@item:inlistbox", "Use region defaults") : Qt.locale().dayName(day),
            }))
            onActivated: index => page.cfg_firstDayOfWeek = model[index].day
            currentIndex: model.findIndex(item => item.day === page.cfg_firstDayOfWeek)
        }

        Item {
            Kirigami.FormData.isSection: true
        }
    }

    view: ListView {
        id: pluginList

        activeFocusOnTab: true
        model: eventPluginsManager.model
        header: Kirigami.InlineViewHeader {
            text: i18nc("@title:column", "Available Add-Ons")
            width: pluginList.width
        }
        headerPositioning: ListView.OverlayHeader

        delegate: QQC2.CheckDelegate {
            id: delegate

            required property var model

            width: pluginList.width
            checked: model.checked
            text: model.display
            icon.source: model.decoration

            onClicked: {
                // Goes through the model's setData.
                model.checked = checked;
                page.checkUnsavedChanges();
            }

            contentItem: Kirigami.IconTitleSubtitle {
                width: delegate.availableWidth
                icon: icon.fromControlsIcon(delegate.icon)
                title: delegate.text
                subtitle: delegate.model.toolTip
                selected: delegate.highlighted || delegate.pressed
            }
        }
    }
}
