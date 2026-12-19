-- MONO SLATE OLED
-- Per-laptop settings, read by the other modules. `tools/probe.sh` prints
-- the values your laptop reports (panel name, lid switch name).

return {
    -- Apps
    terminal = "ghostty",

    -- Built-in panel. Connector names come from `hyprctl monitors all`.
    -- "auto" scale picks one from the panel's pixel density; set a number
    -- ("1.5", "1.75", "2") to override.
    panel = {
        output   = "eDP-1",
        mode     = "preferred",
        position = "auto",
        scale    = "auto",
    },

    -- Name of the lid switch as libinput reports it (`hyprctl devices`).
    lid = "Lid Switch",

    -- Power key opens the session menu instead of switching the laptop off
    -- at once (holds a logind handle-power-key lock for the session).
    -- Holding the key down still forces power off in firmware.
    powerKeyMenu = true,

    -- Touchpad gestures that drive the shell (overview, dashboard, launcher).
    gestures = {
        fingers  = 4,
        -- Finger travel (touchpad units) for a full open.
        distance = 160,
        -- Fraction of `distance` past which releasing commits.
        commit   = 0.3,
        -- Pinch: how much further the fingers close (drop in libinput's
        -- scale once the pinch is recognised) for a full open.
        pinch    = 0.35,
    },
}
