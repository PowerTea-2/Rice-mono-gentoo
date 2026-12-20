-- ============================================================
-- MONO SLATE OLED — Fedora laptop
-- Hyprland 0.57+ (Lua config). Entry point.
--
-- Modules: ~/.config/hypr/mono_slate/. Per-laptop values (panel, lid
-- switch, power key, gesture distances): mono_slate/settings.lua, changed
-- in ~/.config/hypr/user_settings.lua. Your own additions go in
-- ~/.config/hypr/user.lua, loaded last. Both survive updates of these
-- files.
-- ============================================================

require("mono_slate.environment")
require("mono_slate.monitors")
require("mono_slate.appearance")
require("mono_slate.animations")
require("mono_slate.input")
require("mono_slate.gestures")
require("mono_slate.keybinds")
require("mono_slate.laptop")
require("mono_slate.window_rules")
require("mono_slate.scratchpad")
require("mono_slate.capture")
require("mono_slate.autostart")

-- Optional. A missing file is fine; an error inside it shows in
-- `hyprctl configerrors` like any other.
pcall(require, "user")
