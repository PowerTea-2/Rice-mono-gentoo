// MONO SLATE default layout. Plasma runs this on an empty desktop: for a new
// user while this global theme is set, or when the theme is applied in
// System Settings with "Desktop and window layout" ticked (that replaces
// every panel and widget). It builds what plasma/panel.sh builds:
//
//   top bar  launcher · desktop dots · window title ··· clock ··· stats · tray
//   dock     icon task manager: centred, floating, sized to its icons,
//            moving out of the way of windows
//
// The MONO SLATE widgets and launcher icon come with plasma/panel.sh; without
// them the bar uses Plasma's pager and digital clock instead.

const known = knownWidgetTypes;
const ours = id => known.indexOf(id) >= 0;

// ── Desktops: picture wallpaper, the lock screen's dots if present ──────
const wallpaper = userDataPath("pictures") + "/nothing-dots.png";
for (const desktop of desktopsForActivity(currentActivity())) {
    desktop.wallpaperPlugin = "org.kde.image";
    if (fileExists(wallpaper)) {
        desktop.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
        desktop.writeConfig("Image", "file://" + wallpaper);
    }
}

// ── Top bar (32 px, full width, not floating, like the Quickshell bar) ──
const bar = new Panel;
bar.location = "top";
bar.height = 32;
bar.floating = false;
bar.lengthMode = "fill";
bar.alignment = "center";
bar.hiding = "none";
bar.opacity = "translucent";

const launcher = bar.addWidget("org.kde.plasma.kickoff");
const icon = userDataPath("data", "icons/hicolor/scalable/apps/mono-slate-launcher.svg");
if (fileExists(icon)) {
    launcher.currentConfigGroup = ["General"];
    launcher.writeConfig("icon", icon);
}

bar.addWidget(ours("org.monoslate.dots") ? "org.monoslate.dots" : "org.kde.plasma.pager");
if (ours("org.monoslate.windowtitle")) {
    bar.addWidget("org.monoslate.windowtitle");
}
// Two expanding spacers keep the clock centred on the screen.
bar.addWidget("org.kde.plasma.panelspacer");
bar.addWidget(ours("org.monoslate.clock") ? "org.monoslate.clock" : "org.kde.plasma.digitalclock");
bar.addWidget("org.kde.plasma.panelspacer");
if (ours("org.monoslate.stats")) {
    bar.addWidget("org.monoslate.stats");
}
bar.addWidget("org.kde.plasma.systemtray");

// ── Dock ─────────────────────────────────────────────────────────────────
const dock = new Panel;
dock.location = "bottom";
dock.height = 44;
dock.addWidget("org.kde.plasma.icontasks");
dock.floating = true;
dock.lengthMode = "fit";
dock.alignment = "center";
dock.hiding = "dodgewindows";
dock.opacity = "translucent";
