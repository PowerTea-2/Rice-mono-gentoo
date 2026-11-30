import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// One entry in notification history. While the D-Bus notification is alive
// its fields bind to it (so replacements via replaces_id update in place);
// when it closes, the last values are frozen and actions are dropped.
QtObject {
    id: entry

    property Notification notification: null
    readonly property bool alive: notification !== null
    readonly property double time: _time
    property double _time: Date.now()

    signal replaced()
    // The sending app withdrew it (e.g. a finished download): drop from history.
    signal withdrawn()

    // Popup state, owned by the Notifications service.
    property bool popup: false
    property bool hovered: false

    // Frozen copies, used once the notification is gone.
    property string _appName
    property string _appIcon
    property string _summary
    property string _body
    property string _image
    property int _urgency: NotificationUrgency.Normal

    readonly property string appName: alive ? (notification.appName || "Unknown") : _appName
    readonly property string appIcon: alive ? notification.appIcon : _appIcon
    readonly property string summary: alive ? notification.summary : _summary
    readonly property string body: alive ? notification.body : _body
    readonly property string image: alive ? notification.image : _image
    readonly property int urgency: alive ? notification.urgency : _urgency
    readonly property bool critical: urgency === NotificationUrgency.Critical
    readonly property var actions: alive ? notification.actions.filter(a => a.identifier !== "default") : []
    readonly property var defaultAction: {
        if (!alive) return null;
        for (const a of notification.actions) if (a.identifier === "default") return a;
        return null;
    }

    // Icon: explicit image wins, then an app icon (theme name or path).
    readonly property string iconSource: {
        if (image !== "") return image;
        if (appIcon === "") return "";
        if (appIcon.startsWith("/") || appIcon.startsWith("file:")) return appIcon.startsWith("/") ? "file://" + appIcon : appIcon;
        return Quickshell.iconPath(appIcon, true);
    }

    function freeze() {
        if (!alive) return;
        _appName = notification.appName || "Unknown";
        _appIcon = notification.appIcon;
        _summary = notification.summary;
        _body = notification.body;
        _image = notification.image.startsWith("image://") ? "" : notification.image;   // provider images die with it
        _urgency = notification.urgency;
    }

    // The sender replaced the content (replaces_id): restart from "now".
    function touch() {
        _time = Date.now();
        replaced();
    }

    property Connections _watch: Connections {
        target: entry.notification
        function onClosed(reason) {
            entry.freeze();
            entry.notification = null;
            if (reason === NotificationCloseReason.CloseRequested) entry.withdrawn();
        }
        // Replacement (same id, new content) re-surfaces the popup.
        function onSummaryChanged() { entry.touch(); }
        function onBodyChanged() { entry.touch(); }
    }
}
