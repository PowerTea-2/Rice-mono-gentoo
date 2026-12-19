import QtQuick
import qs.core
import qs.components
import qs.services

// Power profile picker (power-profiles-daemon / tuned-ppd), through the
// Profiles service so the daemon is only touched when it exists.
Card {
    id: card

    title: "POWER PROFILE"
    trailing: Profiles.label(Profiles.current) + (Profiles.degraded !== "" && Profiles.performance ? "  ·  " + Profiles.degraded : "")

    Row {
        width: parent.width
        spacing: Theme.space.s

        Repeater {
            model: Profiles.choices

            Chip {
                id: profileChip
                required property int modelData
                width: (parent.width - parent.spacing * (Profiles.choices.length - 1)) / Profiles.choices.length
                implicitHeight: 30
                highlighted: Profiles.current === modelData
                onClicked: Profiles.set(modelData)

                Glyph {
                    text: Icons.profile(profileChip.modelData)
                    color: profileChip.highlighted ? Theme.color.text : Theme.color.textMuted
                }
                Txt {
                    text: Profiles.label(profileChip.modelData)
                    color: profileChip.highlighted ? Theme.color.text : Theme.color.textSecondary
                    font.pixelSize: Theme.size.tiny
                    font.letterSpacing: 1.2
                }
            }
        }
    }
}
