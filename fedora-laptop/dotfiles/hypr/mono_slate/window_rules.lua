-- MONO SLATE OLED
-- Window rules: dialogs and utility windows (the desktop's, plus Fedora's
-- GNOME utilities that open on a laptop)

-- Modal dialogs
hl.window_rule({
    name = "mono-slate-modal-dialogs",
    match = {
        modal = true,
    },
    float = true,
    center = true,
})

-- PulseAudio Volume Control
hl.window_rule({
    name = "mono-slate-pavucontrol",
    match = {
        class = "^org[.]pulseaudio[.]pavucontrol$",
    },
    float = true,
    center = true,
    size = { 850, 600 },
})

-- Display configuration
hl.window_rule({
    name = "mono-slate-nwg-displays",
    match = {
        class = "^nwg-displays$",
    },
    float = true,
    center = true,
    size = { 1000, 700 },
})

-- Archive manager
hl.window_rule({
    name = "mono-slate-file-roller",
    match = {
        class = "^org[.]gnome[.]FileRoller$",
    },
    float = true,
    center = true,
    size = { 850, 600 },
})

-- Calculators
hl.window_rule({
    name = "mono-slate-qalculate",
    match = {
        class = "^qalculate-gtk$",
    },
    float = true,
    center = true,
    size = { 560, 400 },
})

hl.window_rule({
    name = "mono-slate-gnome-calculator",
    match = {
        class = "^org[.]gnome[.]Calculator$",
    },
    float = true,
    center = true,
})

-- Network connection editor (Wi-Fi details beyond the dashboard)
hl.window_rule({
    name = "mono-slate-nm-editor",
    match = {
        class = "^nm-connection-editor$",
    },
    float = true,
    center = true,
    size = { 800, 560 },
})

-- File chooser portal dialogs
hl.window_rule({
    name = "mono-slate-portal-dialogs",
    match = {
        class = "^xdg-desktop-portal-gtk$",
    },
    float = true,
    center = true,
    size = { 1000, 640 },
})
