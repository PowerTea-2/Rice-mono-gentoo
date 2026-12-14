import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils

KCMUtils.SimpleKCM {
    property alias cfg_maxWidth: maxWidth.value
    property alias cfg_showClass: showClass.checked
    property int cfg_maxWidthDefault
    property bool cfg_showClassDefault

    Kirigami.FormLayout {
        QQC2.SpinBox {
            id: maxWidth
            Kirigami.FormData.label: i18nc("@label:spinbox", "Maximum width:")
            from: 80
            to: 2000
            stepSize: 20
            textFromValue: (value, locale) => i18nc("@item:valuesuffix pixels", "%1 px", value)
            valueFromText: (text, locale) => parseInt(text)
        }
        QQC2.CheckBox {
            id: showClass
            Kirigami.FormData.label: i18nc("@label", "Application:")
            text: i18nc("@option:check", "Show the application name before the title")
        }
    }
}
