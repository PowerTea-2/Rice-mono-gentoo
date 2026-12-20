-- MONO SLATE OLED
-- Environment and session integration (Fedora, AMD graphics)

local home = os.getenv("HOME")

local function exists(path)
    local f = io.open(path, "r")
    if f then f:close() end
    return f ~= nil
end

-- Qt apps follow the Hyprland Qt theme when hyprqt6engine is installed
-- (Fedora: the solopasha/hyprland COPR). Without it, Qt keeps its default.
if exists("/usr/lib64/qt6/plugins/platformthemes/libhyprqt6engine.so") then
    hl.env("QT_QPA_PLATFORMTHEME", "hyprqt6engine")
end
hl.env("QT_QUICK_CONTROLS_STYLE", "Fusion")

-- Electron and Chromium apps run natively on Wayland (no XWayland: less
-- power, sharp text at fractional scale).
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

-- Cursor: MONO SLATE's (install.sh links ../dotfiles/icons/MonoSlate to
-- ~/.icons), else DMZ-White, else Adwaita. Hyprland draws it for apps that
-- name a cursor shape and hands it to GTK (gsettings) and XWayland apps.
-- Hyprcursor is off so a hyprcursor theme elsewhere can't take over.
local cursor = "Adwaita"
for _, theme in ipairs({ "MonoSlate", "DMZ-White", "dmz-aa" }) do
    for _, dir in ipairs({ home .. "/.icons/", home .. "/.local/share/icons/", "/usr/share/icons/" }) do
        if cursor == "Adwaita" and exists(dir .. theme .. "/cursors/left_ptr") then
            cursor = theme
        end
    end
end
hl.env("XCURSOR_THEME", cursor)
hl.env("XCURSOR_SIZE", "24")

hl.config({
    misc = {
        allow_session_lock_restore = true,
    },
    cursor = {
        enable_hyprcursor = false,
    },
})
