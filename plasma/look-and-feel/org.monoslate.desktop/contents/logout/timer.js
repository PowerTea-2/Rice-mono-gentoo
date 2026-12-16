.pragma library

// Shared by the logout screen's views (one per screen, one QML engine): a
// key pressed on any screen stops the countdown on all of them.

var callbacks = [];

function addCancelAutoTriggerCallback(callback) {
    callbacks.push(callback);
}

function cancelAutoTrigger() {
    callbacks.forEach(function (c) {
        if (c) {
            c();
        }
    });
}
