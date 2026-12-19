import QtQuick
import QtQuick.Window
import Quickshell.Services.Notifications
import Quickshell.Services.Mpris
import qs.core
import qs.services
import qs.panels.notifications

// Logic check for the notification service: popup timeouts (Quickshell hands
// over the D-Bus value in milliseconds), expiry, popups waiting for a slot,
// replacing instead of stacking (stack tags, now playing, repeats), unread
// state and the card's mouse buttons.
Window {
    width: 10; height: 10; visible: true

    Component { id: notif; Notification {} }
    Component { id: action; NotificationAction {} }
    Component { id: cardC; NotificationCard {} }

    function expect(cond, what) { if (!cond) throw new Error("notify_check: " + what); }

    function add(o) {
        Notifications.add(notif.createObject(this, o));
        return Notifications.entries[0];
    }

    function has(e) { return Notifications.entries.indexOf(e) >= 0; }

    Component.onCompleted: {
        Config.notifications.server = true;
        Config.notifications.dnd = false;
        Config.notifications.timeout = 5000;
        Config.notifications.maxPopups = 4;
        const T = e => Notifications.timeoutFor(e);

        // ── Timeouts ───────────────────────────────────────────────────────
        expect(T(add({ appName: "A", summary: "8 s", expireTimeout: 8000 })) === 8000, "8000 ms request is 8 s");
        expect(T(add({ appName: "A", summary: "default" })) === 5000, "-1 uses the configured default");
        expect(T(add({ appName: "A", summary: "secs", expireTimeout: 3 })) === 3000, "a value under 100 reads as seconds");
        expect(T(add({ appName: "A", summary: "never" , expireTimeout: 0 })) === 5000, "never-expire without buttons times out");
        expect(T(add({ appName: "A", summary: "call", expireTimeout: 0,
                      actions: [action.createObject(this, { identifier: "answer", text: "Answer" })] })) === 0,
               "never-expire with buttons stays");
        expect(T(add({ appName: "A", summary: "long", expireTimeout: 600000 })) === 60000, "capped at 60 s");
        expect(T(add({ appName: "A", summary: "short", expireTimeout: 500 })) === 2000, "at least 2 s");
        expect(T(add({ appName: "B", summary: "crit", expireTimeout: 4000, urgency: NotificationUrgency.Critical })) === 0,
               "critical stays");
        Config.notifications.appTimeouts = false;
        expect(T(add({ appName: "A", summary: "8 s off", expireTimeout: 8000 })) === 5000, "app timeouts off: the default");
        expect(T(add({ appName: "B", summary: "crit off", urgency: NotificationUrgency.Critical })) === 0,
               "app timeouts off: critical still stays");
        Config.notifications.appTimeouts = true;
        Notifications.clearAll();

        // ── Expiry ─────────────────────────────────────────────────────────
        const now = Date.now();
        const a = add({ appName: "Mail", summary: "m1", expireTimeout: 4000 });
        Notifications.tick(now + 3900);
        expect(a.popup, "popup still up before its timeout");
        Notifications.tick(now + 4100);
        expect(!a.popup && has(a), "popup hides after its timeout, stays in history");

        const b = add({ appName: "Mail", summary: "m2" });
        b.hovered = true;
        Notifications.tick(now + 60000);
        expect(b.popup, "hovered popup holds");
        b.hovered = false;
        Notifications.tick(now + 60000 + 4900);
        expect(b.popup, "timeout restarts after hover");
        Notifications.tick(now + 60000 + 5100);
        expect(!b.popup, "then expires");

        const h = add({ appName: "Mail", summary: "m3" });
        h.hovered = true;
        Notifications.hidePopup(h);
        expect(!h.hovered, "hiding a popup clears its hover hold");
        Notifications.clearAll();

        Config.notifications.maxPopups = 2;
        const w1 = add({ appName: "W", summary: "w1" });
        const w2 = add({ appName: "W", summary: "w2" });
        const w3 = add({ appName: "W", summary: "w3" });
        Notifications.tick(now + 5100);
        expect(!w3.popup && !w2.popup && w1.popup, "a popup waiting for a slot doesn't time out unseen");
        Notifications.tick(now + 5100 + 4900);
        expect(w1.popup, "its timeout starts once shown");
        Notifications.tick(now + 5100 + 5100);
        expect(!w1.popup, "and then runs out");
        Config.notifications.maxPopups = 4;
        Notifications.clearAll();

        // ── Now playing ────────────────────────────────────────────────────
        const p1 = Mpris.p1, p2 = Mpris.p2;
        const t1 = add({ appName: "Spotify", summary: "Teardrop", body: "Massive Attack" });
        expect(t1.nowPlaying, "names the playing track");
        p1.trackTitle = "Angel";
        const t2 = add({ appName: "Spotify", summary: "Angel", body: "Massive Attack — Mezzanine" });
        expect(t2.nowPlaying && !has(t1) && has(t2), "next track replaces the last");
        expect(!t1.popup && !t1.alive, "replaced popup hidden, its notification closed");

        const t3 = add({ appName: "Spotify", summary: "Inertia Creeps", body: "Massive Attack" });
        expect(!t3.nowPlaying && has(t2), "sent before MPRIS names the track: waits");
        p1.trackTitle = "Inertia Creeps";
        Notifications.recheckNowPlaying();
        expect(t3.nowPlaying && !has(t2), "recognised once MPRIS catches up");

        p1.trackTitle = "Rock & Roll";
        const t4 = add({ appName: "Spotify", summary: "Now playing", body: "<b>Rock &amp; Roll</b> — Led Zeppelin" });
        expect(t4.nowPlaying && !has(t3), "markup and entities in the body");

        const ad = add({ appName: "Spotify", summary: "Spotify Premium", body: "Try it free" });
        expect(!ad.nowPlaying && has(t4) && has(ad), "other notifications from a player stay");

        Config.notifications.trackPopups = false;
        p1.trackTitle = "Unfinished Sympathy";
        const t5 = add({ appName: "Spotify", summary: "Unfinished Sympathy", body: "Massive Attack" });
        expect(t5.nowPlaying && !t5.popup && has(t5) && !has(t4), "track popups off: in history, no popup");
        const t6 = add({ appName: "Spotify", summary: "Safe from Harm", body: "Massive Attack" });
        expect(t6.popup, "track popups off: popup until recognised");
        p1.trackTitle = "Safe from Harm";
        Notifications.recheckNowPlaying();
        expect(t6.nowPlaying && !t6.popup && !has(t5), "then hidden");
        Config.notifications.trackPopups = true;

        p2.trackTitle = "Go";
        const f1 = add({ appName: "Firefox", summary: "Meeting", body: "Go to room 4" });
        expect(!f1.nowPlaying, "a short title only counts as the whole summary");
        const f2 = add({ appName: "Firefox", summary: "Go", body: "YouTube" });
        expect(f2.nowPlaying && has(f1), "short title as the summary counts");
        p1.trackTitle = "Teardrop";
        p2.trackTitle = "Lecture";
        Notifications.clearAll();

        // ── Stack tags ─────────────────────────────────────────────────────
        const v1 = add({ appName: "volume", summary: "Volume 40%", hints: { "x-dunst-stack-tag": "vol" } });
        const v2 = add({ appName: "volume", summary: "Volume 45%", hints: { "x-dunst-stack-tag": "vol" } });
        expect(!has(v1) && has(v2) && v2.repeats === 1, "same stack tag replaces");
        const c1 = add({ appName: "volume", summary: "Muted", hints: { "x-canonical-private-synchronous": "vol2" } });
        const c2 = add({ appName: "volume", summary: "Unmuted", hints: { "x-canonical-private-synchronous": "vol2" } });
        expect(!has(c1) && has(c2) && has(v2), "x-canonical-private-synchronous too, per tag");
        const o1 = add({ appName: "brightness", summary: "50%", hints: { "x-dunst-stack-tag": "vol" } });
        expect(has(o1) && has(v2), "tags only match within an app");
        Notifications.clearAll();

        // ── Repeats ────────────────────────────────────────────────────────
        const d1 = add({ appName: "Battery", summary: "Low battery", body: "15% left" });
        const d2 = add({ appName: "Battery", summary: "Low battery", body: "15% left" });
        const d3 = add({ appName: "Battery", summary: "Low battery", body: "15% left" });
        expect(!has(d1) && !has(d2) && has(d3) && d3.repeats === 3, "identical notifications fold, counted");
        const d4 = add({ appName: "Battery", summary: "Low battery", body: "9% left" });
        const d5 = add({ appName: "Other", summary: "Low battery", body: "9% left" });
        expect(has(d3) && has(d4) && has(d5) && d4.repeats === 1, "different text or app stays separate");
        Notifications.clearAll();

        // ── Unread ─────────────────────────────────────────────────────────
        Notifications._readAt = Date.now() - 1000;
        add({ appName: "U", summary: "one" });
        add({ appName: "U", summary: "two" });
        add({ appName: "U", summary: "two" });
        expect(Notifications.unread === 2, "unread counts history, not arrivals (" + Notifications.unread + ")");
        Notifications.markRead();
        expect(Notifications.unread === 0, "read once the center opens");
        Notifications.clearAll();

        const r1 = add({ appName: "R", summary: "progress 10%" });
        const born = r1.created;
        r1._time = born + 5000;            // as touch() does on a replacement
        expect(r1.created === born && r1.time === born + 5000, "arrival time stays put on replacement");
        Notifications.clearAll();

        Notifications._readAt = Date.now() - 1000;
        const k1 = add({ appName: "K", summary: "Disk full", urgency: NotificationUrgency.Critical });
        expect(Notifications.unreadCritical, "unread critical: accent badge");
        Notifications.markRead();
        const k2 = add({ appName: "K2", summary: "mail" });
        k2._created = Notifications._readAt + 1000;   // arrived after reading
        expect(Notifications.unread === 1 && !Notifications.unreadCritical && has(k1),
               "a read critical one doesn't colour a newer normal one");
        Notifications.clearAll();

        // ── Card mouse buttons ─────────────────────────────────────────────
        const def = action.createObject(this, { identifier: "default", text: "Open" });
        const m1 = add({ appName: "M", summary: "click me", actions: [def] });
        const card = cardC.createObject(this, { entry: m1, countdown: true, width: 380 });
        let hides = 0, dismisses = 0;
        card.hideRequested.connect(() => hides++);
        card.dismissRequested.connect(() => dismisses++);
        card.click(Qt.RightButton);
        expect(hides === 1 && def.invoked === 0, "right-click hides without the action");
        card.click(Qt.MiddleButton);
        expect(dismisses === 1 && def.invoked === 0, "middle-click dismisses");
        card.click(Qt.LeftButton);
        expect(def.invoked === 1 && !has(m1), "left-click runs the default action");
        const m2 = add({ appName: "M", summary: "no action" });
        card.entry = m2;
        card.click(Qt.LeftButton);
        expect(hides === 2, "left-click without a default action hides");
        card.destroy();
        Notifications.clearAll();

        // ── Quiet and the center ───────────────────────────────────────────
        Config.notifications.dnd = true;
        const q1 = add({ appName: "Q", summary: "quiet" });
        const q2 = add({ appName: "Q", summary: "loud", urgency: NotificationUrgency.Critical });
        expect(!q1.popup && q2.popup, "Do Not Disturb holds all but critical popups");
        Config.notifications.dnd = false;
        const q3 = add({ appName: "Q", summary: "seen" });
        ShellState.toggleOverlay("notifications");
        expect(!q3.popup && has(q3), "opening the center clears popups, keeps history");
        ShellState.closeOverlay();
        Notifications.clearAll();

        console.log("notify_check OK");
    }
}
