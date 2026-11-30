pragma Singleton
import QtQml
QtObject {
    property MprisPlayer p1: MprisPlayer {}
    property MprisPlayer p2: MprisPlayer { identity: "Firefox"; trackTitle: "Lecture"; isPlaying: false }
    property var players: ({ values: [p1, p2] })
}
