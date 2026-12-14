import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils

KCMUtils.SimpleKCM {
    id: page

    property alias cfg_timeFormat: timeFormat.text
    property alias cfg_dateFormat: dateFormat.text
    property alias cfg_showDate: showDate.checked
    property string cfg_timeFormatDefault
    property string cfg_dateFormatDefault
    property bool cfg_showDateDefault

    readonly property date sample: new Date()

    Kirigami.FormLayout {
        QQC2.TextField {
            id: timeFormat
            Kirigami.FormData.label: i18nc("@label:textbox", "Time format:")
            placeholderText: "HH:mm"
        }
        QQC2.Label {
            text: i18nc("@info", "Shows as %1", Qt.formatDateTime(page.sample, timeFormat.text || "HH:mm"))
            opacity: 0.7
        }

        QQC2.CheckBox {
            id: showDate
            Kirigami.FormData.label: i18nc("@label", "Date:")
            text: i18nc("@option:check", "Show the date beside the time")
        }
        QQC2.TextField {
            id: dateFormat
            enabled: showDate.checked
            Kirigami.FormData.label: i18nc("@label:textbox", "Date format:")
            placeholderText: "ddd dd MMM"
        }
        QQC2.Label {
            enabled: showDate.checked
            text: i18nc("@info", "Shows as %1",
                        Qt.formatDateTime(page.sample, dateFormat.text || "ddd dd MMM").toUpperCase())
            opacity: 0.7
        }

        QQC2.Label {
            Layout.maximumWidth: Kirigami.Units.gridUnit * 20
            wrapMode: Text.Wrap
            text: i18nc("@info", "Qt date format codes: HH hour, mm minute, ddd short weekday, dd day, MMM short month.")
            opacity: 0.7
        }
    }
}
