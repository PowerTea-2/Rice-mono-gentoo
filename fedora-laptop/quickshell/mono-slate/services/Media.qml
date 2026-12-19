pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris
import qs.core

// MPRIS players. `player` is the one the UI controls: the user's explicit
// choice if still present, otherwise a playing player, otherwise the first.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property var _chosen: null

    readonly property MprisPlayer player: {
        if (_chosen && players.indexOf(_chosen) >= 0) return _chosen;
        for (const p of players) if (p.isPlaying) return p;
        return players.length > 0 ? players[0] : null;
    }

    readonly property bool available: player !== null
    readonly property bool playing: available && player.isPlaying

    function choose(p) { _chosen = p; }

    function cycle(delta: int) {
        if (players.length < 2) return;
        const i = Math.max(0, players.indexOf(player));
        _chosen = players[(i + delta + players.length) % players.length];
    }

    function title(p) { return p ? (p.trackTitle || p.identity || "Unknown") : ""; }
    function artist(p) { return p ? (p.trackArtist || "") : ""; }

    function formatTime(s) {
        if (!(s >= 0) || !isFinite(s)) return "--:--";
        s = Math.floor(s);
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60;
        const mm = h > 0 ? String(m).padStart(2, "0") : String(m);
        return (h > 0 ? h + ":" : "") + mm + ":" + String(sec).padStart(2, "0");
    }

    // `position` isn't reactive by design (see MprisPlayer docs); tick it
    // once a second, only while something is playing and the panel is open.
    Timer {
        interval: 1000
        repeat: true
        running: root.playing && ShellState.dashboardOpen
        onTriggered: root.player.positionChanged()
    }
}
