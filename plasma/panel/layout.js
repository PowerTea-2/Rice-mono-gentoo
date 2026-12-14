// MONO SLATE panel layout, run by plasma/panel.sh through
// org.kde.PlasmaShell.evaluateScript; panel.sh fills in the launcher icon
// path (ICON) first.
//
// Top bar, like the Quickshell one (32 px, full width, not floating):
//   [launcher][desktop dots][window title] ··· [clock] ··· [stats][tray]
// The existing bottom panel becomes a dock: only its task manager stays,
// centred, floating, sized to its icons, moving out of the way of windows.
//
// Safe to re-run: a bar made by an earlier run is replaced.

const ICON = "@ICON@";
const TASK_MANAGERS = ["org.kde.plasma.icontasks", "org.kde.plasma.taskmanager"];

function types(panel) {
    return panel.widgets().map(w => w.type);
}

function isOurs(panel) {
    return types(panel).some(t => t.startsWith("org.monoslate."));
}

// Widgets locked from the desktop menu: unlock for the change, lock again
// after. (Locked by the system administrator: Plasma refuses the script.)
const wasLocked = immutability() === "userImmutable";
if (wasLocked) {
    setImmutability("mutable");
}

// ── Check before changing anything ─────────────────────────────────────
const existing = panels();
const foreignTop = existing.filter(p => p.location === "top" && p.screen === 0 && !isOurs(p));
if (foreignTop.length > 0) {
    print("error: there is already a top panel on the main screen. Remove or move it first, then re-run.\n");
} else {
    // Keep the launcher shortcut the user has (Alt+F1 by default).
    let shortcut = "Alt+F1";
    for (const p of existing) {
        for (const w of p.widgets("org.kde.plasma.kickoff")) {
            if (w.globalShortcut) {
                shortcut = w.globalShortcut;
            }
        }
    }

    // ── Earlier MONO SLATE bar ─────────────────────────────────────────
    for (const p of existing) {
        if (isOurs(p)) {
            p.remove();
            print("removed the previous MONO SLATE bar\n");
        }
    }

    // ── Dock: the bottom panel on the main screen ──────────────────────
    let dock = panels().find(p => p.location === "bottom" && p.screen === 0);
    if (dock) {
        // Free the launcher shortcut before the new launcher takes it.
        for (const w of dock.widgets()) {
            if (TASK_MANAGERS.indexOf(w.type) < 0) {
                if (w.type === "org.kde.plasma.kickoff") {
                    w.globalShortcut = "";
                }
                print("dock: removed " + w.type + "\n");
                w.remove();
            }
        }
    } else {
        dock = new Panel;
        dock.location = "bottom";
        dock.height = 44;
        print("dock: created\n");
    }
    if (!types(dock).some(t => TASK_MANAGERS.indexOf(t) >= 0)) {
        dock.addWidget("org.kde.plasma.icontasks");
        print("dock: added the icon task manager\n");
    }
    dock.floating = true;
    dock.lengthMode = "fit";
    dock.alignment = "center";
    dock.hiding = "dodgewindows";
    dock.opacity = "translucent";

    // ── Top bar ────────────────────────────────────────────────────────
    const bar = new Panel;
    bar.location = "top";
    bar.height = 32;
    bar.floating = false;
    bar.lengthMode = "fill";
    bar.alignment = "center";
    bar.hiding = "none";
    // Always 88 % (the Plasma Style's translucent panel), like the bar.
    bar.opacity = "translucent";

    const launcher = bar.addWidget("org.kde.plasma.kickoff");
    launcher.currentConfigGroup = ["General"];
    launcher.writeConfig("icon", ICON);
    launcher.globalShortcut = shortcut;

    bar.addWidget("org.monoslate.dots");
    bar.addWidget("org.monoslate.windowtitle");
    // Two expanding spacers keep the clock centred on the screen.
    bar.addWidget("org.kde.plasma.panelspacer");
    bar.addWidget("org.monoslate.clock");
    bar.addWidget("org.kde.plasma.panelspacer");
    bar.addWidget("org.monoslate.stats");
    bar.addWidget("org.kde.plasma.systemtray");

    print("bar: " + types(bar).join(" ") + "\n");
    print("dock: " + types(dock).join(" ") + "\n");
    print("launcher shortcut: " + shortcut + "\n");
}

if (wasLocked) {
    setImmutability("userImmutable");
}
