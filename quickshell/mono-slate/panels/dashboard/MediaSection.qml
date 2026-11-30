import QtQuick
import qs.core
import qs.components
import qs.services

// Full now-playing view.
Column {
    spacing: Theme.space.m

    MediaCard {
        width: parent.width
        compact: false
    }
}
