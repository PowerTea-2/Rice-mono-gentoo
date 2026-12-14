import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils

KCMUtils.SimpleKCM {
    property alias cfg_slots: slots.value
    property int cfg_slotsDefault

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: slots
            Kirigami.FormData.label: i18nc("@label:spinbox", "Dots:")
            from: 1
            to: 20
        }
        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            wrapMode: Text.Wrap
            opacity: 0.7
            text: i18nc("@info", "Always shown, even before the desktops exist. Clicking a dot past the last desktop adds desktops up to it; remove them in System Settings → Virtual Desktops.")
        }
    }
}
