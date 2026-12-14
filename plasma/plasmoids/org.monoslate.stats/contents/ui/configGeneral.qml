import QtQuick
import QtQuick.Controls as QQC2
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCMUtils

KCMUtils.SimpleKCM {
    property alias cfg_showCpu: cpu.checked
    property alias cfg_showRam: ram.checked
    property alias cfg_showGpu: gpu.checked
    property bool cfg_showCpuDefault
    property bool cfg_showRamDefault
    property bool cfg_showGpuDefault

    Kirigami.FormLayout {
        QQC2.CheckBox {
            id: cpu
            Kirigami.FormData.label: i18nc("@label", "Show:")
            text: i18nc("@option:check", "CPU")
        }
        QQC2.CheckBox {
            id: ram
            text: i18nc("@option:check", "RAM")
        }
        QQC2.CheckBox {
            id: gpu
            text: i18nc("@option:check", "GPU (when a load sensor exists)")
        }
    }
}
