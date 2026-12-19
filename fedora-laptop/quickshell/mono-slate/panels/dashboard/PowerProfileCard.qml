import QtQuick
import Quickshell.Services.UPower
import qs.core
import qs.components

// Loaded only when a PowerProfiles D-Bus service exists (see Power service),
// so systems without power-profiles-daemon never touch this module.
Card {
    id: card

    title: "POWER PROFILE"
    trailing: PowerProfile.toString(PowerProfiles.profile).toUpperCase()

    readonly property var profiles: PowerProfiles.hasPerformanceProfile
        ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
        : [PowerProfile.PowerSaver, PowerProfile.Balanced]

    Row {
        width: parent.width
        spacing: Theme.space.s

        Repeater {
            model: card.profiles

            Chip {
                id: profileChip
                required property int modelData
                width: (parent.width - parent.spacing * (card.profiles.length - 1)) / card.profiles.length
                implicitHeight: 30
                highlighted: PowerProfiles.profile === modelData
                onClicked: PowerProfiles.profile = modelData

                Txt {
                    text: PowerProfile.toString(profileChip.modelData).toUpperCase()
                    color: profileChip.highlighted ? Theme.color.text : Theme.color.textSecondary
                    font.pixelSize: Theme.size.tiny
                    font.letterSpacing: 1.2
                }
            }
        }
    }
}
