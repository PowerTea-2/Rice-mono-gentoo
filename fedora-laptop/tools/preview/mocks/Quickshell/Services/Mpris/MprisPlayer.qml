import QtQml
QtObject {
    property string identity: "Spotify"
    property string trackTitle: "Teardrop"
    property string trackArtist: "Massive Attack"
    property string trackAlbum: "Mezzanine"
    property string trackArtUrl: ""
    property bool isPlaying: true
    property real position: 134
    property real length: 330
    property bool positionSupported: true
    property bool lengthSupported: true
    property bool canSeek: true
    property bool canGoNext: true
    property bool canGoPrevious: true
    property bool canTogglePlaying: true
    function togglePlaying() { isPlaying = !isPlaying; }
    function next() {} function previous() {}
}
