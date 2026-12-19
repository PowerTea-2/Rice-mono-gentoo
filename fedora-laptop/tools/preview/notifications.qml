import QtQuick
import QtQuick.Window
import Quickshell.Services.Notifications
import qs.core
import qs.services
import qs.panels.notifications

// Preview: popup cards (left) and the notification center (right).
Window {
    width: 940
    height: 720
    visible: true
    color: "#000"

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#3a3d42" }
            GradientStop { position: 1.0; color: "#1c1f24" }
        }
    }

    Component { id: notif; Notification {} }
    Component { id: action; NotificationAction {} }

    Component.onCompleted: {
        Config.notifications.server = true;
        const mk = (o) => { const n = notif.createObject(this, o); Notifications.add(n); return n; };
        mk({ appName: "Thunar", summary: "Copy complete", body: "3 files copied to <b>~/Pictures</b>", appIcon: "thunar" });
        mk({ appName: "MONO SLATE Capture", summary: "Recording saved",
             body: "Recording_2026-11-30_21-40-12.mp4 · 42 seconds", appIcon: "" });
        mk({ appName: "Discord", summary: "nyx", body: "are you pushing the dashboard tonight?", appIcon: "",
             actions: [action.createObject(this, { identifier: "reply", text: "Reply" }),
                       action.createObject(this, { identifier: "mark", text: "Mark read" })] });
        mk({ appName: "Discord", summary: "nyx", body: "the dot matrix graphs look sick", appIcon: "" });
        mk({ appName: "Battery Monitor", summary: "Disk almost full", body: "/ has 4% free space remaining.",
             urgency: NotificationUrgency.Critical, appIcon: "" });
        // Folded repeats show a count; consecutive tracks replace each other.
        for (let i = 0; i < 3; i++) mk({ appName: "Updates", summary: "3 updates available", body: "emerge -uDN @world", appIcon: "" });
        mk({ appName: "Spotify", summary: "Angel", body: "Massive Attack", appIcon: "" });
        mk({ appName: "Spotify", summary: "Teardrop", body: "Massive Attack", appIcon: "" });
    }

    // Regression: dismissing while cards are on screen must not leave
    // delegates reading a destroyed entry (live bug, Phase 4 first run).
    Timer {
        interval: 600
        running: true
        onTriggered: {
            Notifications.dismiss(Notifications.entries[1]);
            Notifications.add(notif.createObject(this, { appName: "Test", summary: "Added after dismiss" }));
        }
    }

    Column {
        x: 20; y: 20
        width: 380
        spacing: 8
        Repeater {
            model: Notifications.popups.slice(0, 3)
            NotificationCard { required property var modelData; width: 380; entry: modelData; elevated: true }
        }
    }

    NotificationCenterContent {
        anchors { top: parent.top; right: parent.right; topMargin: 20; rightMargin: 20 }
        maxHeight: 680
    }
}
