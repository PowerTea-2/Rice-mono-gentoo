-- MONO SLATE OLED
-- Keyboard and touchpad

hl.config({
    input = {
        kb_layout = "us",
        follow_mouse = 1,
        sensitivity = 0,

        touchpad = {
            natural_scroll = true,
            disable_while_typing = true,

            -- Tap to click: one finger left, two right, three middle.
            tap_to_click = true,
            tap_and_drag = true,

            -- Pressing the pad with two fingers is a right click, three a
            -- middle click, anywhere on the pad (instead of corner zones).
            clickfinger_behavior = true,

            -- Three-finger drag: moving three fingers drags as if the button
            -- were held (select text, move a window by its title bar, drag
            -- files). It also means three-finger swipes don't exist, which is
            -- why the gestures use four fingers.
            drag_3fg = 1,
        },
    },
})
