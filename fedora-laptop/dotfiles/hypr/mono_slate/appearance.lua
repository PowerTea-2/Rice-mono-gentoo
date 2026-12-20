-- MONO SLATE OLED
-- Look: true black, opaque windows, no shadows.
--
-- OLED pixels that show black are off, so black costs no power and doesn't
-- wear the panel. Shadows cost GPU time and show nothing over black, so
-- they're off. Windows are opaque; inactive ones are dimmed a little instead
-- of made translucent (the desktop's 0.82 opacity), which keeps the same
-- focus cue and lights fewer pixels.
--
-- Blur is on, with the desktop's settings, for windows that ask to be
-- see-through, such as Ghostty's background (its mono-slate-oled theme).
-- Hyprland skips it for opaque windows, so they cost nothing extra. The
-- shell's own surfaces have no blur rule.
--
-- Borders: a dim graphite gradient. A bright line that sits in one place for
-- hours (a tiled split) is what burns in, so the brightest stop is a mid
-- grey, not the desktop's near-white.

hl.config({
    general = {
        gaps_in = 4,
        gaps_out = 8,
        border_size = 2,

        col = {
            active_border = {
                colors = {
                    "rgba(9a9a9aff)",
                    "rgba(5a5a5aff)",
                    "rgba(262626ff)",
                    "rgba(5a5a5aff)",
                    "rgba(9a9a9aff)",
                },
                angle = 45,
            },
            inactive_border = "rgba(161616ff)",
        },

        -- Drag borders and gaps to resize; a wider grab zone suits a touchpad.
        resize_on_border = true,
        extend_border_grab_area = 20,

        layout = "dwindle",
    },

    dwindle = {
        force_split = 0,
        preserve_split = false,
        smart_split = false,
        smart_resizing = true,
        use_active_for_splits = true,
        default_split_ratio = 1.0,
        split_width_multiplier = 1.5,
    },

    decoration = {
        -- Matches the shell's corner radius (Theme.radius = 6).
        rounding = 6,

        active_opacity = 1.0,
        inactive_opacity = 1.0,
        fullscreen_opacity = 1.0,

        dim_inactive = true,
        dim_strength = 0.12,
        -- Behind the scratchpad terminal and other special workspaces.
        dim_special = 0.5,

        shadow = {
            enabled = false,
        },

        blur = {
            enabled = true,
            size = 8,
            passes = 3,
            ignore_opacity = true,
            new_optimizations = true,
            xray = false,
            brightness = 0.90,
            contrast = 0.90,
        },
    },

    misc = {
        background_color = "rgba(000000ff)",
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,

        -- Variable refresh only for fullscreen apps (games, video). Outside
        -- fullscreen, a refresh rate that drops when idle makes some OLED
        -- panels flicker.
        vrr = 2,
    },

    cursor = {
        -- A parked cursor is a static white shape: hide it after 3 s, and
        -- while typing.
        inactive_timeout = 3,
        hide_on_key_press = true,
    },

    animations = {
        enabled = true,
    },
})
