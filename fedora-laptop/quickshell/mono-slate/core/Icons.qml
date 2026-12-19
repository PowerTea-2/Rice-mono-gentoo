pragma Singleton

import QtQuick
import Quickshell

// Icon set: Material Design Icons (outline where available) from Symbols
// Nerd Font Mono. Every codepoint below was checked against Nerd Fonts'
// glyphnames.json and the font's cmap. They're above U+FFFF, hence
// String.fromCodePoint rather than "\u" escapes. Use these names, never raw
// codepoints, so the set stays consistent.
Singleton {
    function g(cp) { return String.fromCodePoint(cp); }

    readonly property string coffee: g(0xF06CA)        // md-coffee_outline
    readonly property string volumeHigh: g(0xF057E)    // md-volume_high
    readonly property string volumeMedium: g(0xF0580)  // md-volume_medium
    readonly property string volumeLow: g(0xF057F)     // md-volume_low
    readonly property string volumeOff: g(0xF0581)     // md-volume_off
    readonly property string mic: g(0xF036E)           // md-microphone_outline
    readonly property string micOff: g(0xF036D)        // md-microphone_off
    readonly property string bell: g(0xF009C)          // md-bell_outline
    readonly property string bellOff: g(0xF0A91)       // md-bell_off_outline
    readonly property string bellBadge: g(0xF0178)     // md-bell_badge_outline
    readonly property string ethernet: g(0xF0200)      // md-ethernet
    readonly property string offline: g(0xF0319)       // md-lan_disconnect
    readonly property string wifiOff: g(0xF092E)       // md-wifi_strength_off_outline
    readonly property string lock: g(0xF0341)          // md-lock_outline
    readonly property string logout: g(0xF0343)        // md-logout
    readonly property string sleep: g(0xF0904)         // md-power_sleep
    readonly property string restart: g(0xF0709)       // md-restart
    readonly property string power: g(0xF0425)         // md-power
    readonly property string nightLight: g(0xF0594)    // md-weather_night
    readonly property string previous: g(0xF04AE)      // md-skip_previous
    readonly property string play: g(0xF040A)          // md-play
    readonly property string pause: g(0xF03E4)         // md-pause
    readonly property string next: g(0xF04AD)          // md-skip_next
    readonly property string close: g(0xF0156)         // md-close
    readonly property string settings: g(0xF08BB)      // md-cog_outline
    readonly property string calendar: g(0xF0B66)      // md-calendar_blank_outline
    readonly property string clipboard: g(0xF0A38)     // md-clipboard_text_outline
    readonly property string image: g(0xF0976)         // md-image_outline
    readonly property string link: g(0xF0339)          // md-link_variant
    readonly property string web: g(0xF070F)           // md-search_web
    readonly property string record: g(0xF044A)        // md-record
    readonly property string capsLock: g(0xF0632)      // md-apple_keyboard_caps
    readonly property string event: g(0xF09D3)         // md-calendar_star
    readonly property string gamepad: g(0xF0EB7)       // md-gamepad_variant_outline
    readonly property string wallpaper: g(0xF02EF)     // md-image_multiple_outline
    readonly property string film: g(0xF0FCF)          // md-movie_open_outline
    readonly property string trash: g(0xF09E7)         // md-delete_outline
    readonly property string folder: g(0xF0DCF)        // md-folder_open_outline
    readonly property string action: g(0xF140C)        // md-lightning_bolt_outline
    readonly property string dashboard: g(0xF0A1D)     // md-view_dashboard_outline
    readonly property string scratchpad: g(0xF018D)    // md-console

    // Laptop edition
    readonly property string keyboardLight: g(0xF097B) // md-keyboard_outline
    readonly property string plug: g(0xF06A5)          // md-power_plug
    readonly property string unplug: g(0xF1424)        // md-power_plug_off_outline
    readonly property string batteryAlert: g(0xF0083)  // md-battery_alert
    readonly property string batteryHealth: g(0xF05F6) // md-heart_pulse
    readonly property string profileSaver: g(0xF032A)  // md-leaf
    readonly property string profileBalanced: g(0xF05D1) // md-scale_balance
    readonly property string profilePerformance: g(0xF14DF) // md-rocket_launch_outline
    readonly property string bluetooth: g(0xF00AF)     // md-bluetooth
    readonly property string bluetoothOff: g(0xF00B2)  // md-bluetooth_off
    readonly property string bluetoothConnected: g(0xF00B1) // md-bluetooth_connect
    readonly property string headphones: g(0xF02CB)    // md-headphones
    readonly property string speaker: g(0xF04C3)       // md-speaker
    readonly property string mouse: g(0xF037D)         // md-mouse
    readonly property string keyboard: g(0xF030C)      // md-keyboard
    readonly property string phone: g(0xF011C)         // md-cellphone
    readonly property string watch: g(0xF0589)         // md-watch
    readonly property string laptop: g(0xF0322)        // md-laptop
    readonly property string refresh: g(0xF0450)       // md-refresh
    readonly property string bolt: g(0xF140B)          // md-lightning_bolt
    readonly property string overview: g(0xF11D9)      // md-view_grid_outline
    readonly property string plus: g(0xF0415)          // md-plus
    readonly property string maximize: g(0xF05AF)      // md-window_maximize
    readonly property string restore: g(0xF05B2)       // md-window_restore

    // 0..1 → md-brightness_5 / 6 / 7
    function brightness(level) {
        return level < 0.34 ? g(0xF00DE) : level < 0.67 ? g(0xF00DF) : g(0xF00E0);
    }

    // 0..1 charge → md-battery_10..90 / md-battery, md-battery_charging_10..100;
    // md-battery_alert below 5 % while discharging.
    function battery(fraction, charging) {
        const i = Math.max(1, Math.min(10, Math.round(fraction * 10)));
        if (charging) {
            const c = [0xF089C, 0xF0086, 0xF0087, 0xF0088, 0xF089D, 0xF0089, 0xF089E, 0xF008A, 0xF008B, 0xF0085];
            return g(c[i - 1]);
        }
        if (fraction < 0.05) return batteryAlert;
        return i === 10 ? g(0xF0079) : g(0xF007A + i - 1);
    }

    // BlueZ device icon name (freedesktop: audio-headset, input-mouse, …).
    function device(iconName) {
        const n = String(iconName || "");
        if (/^audio-(headset|headphones)/.test(n)) return headphones;
        if (n.startsWith("audio-")) return speaker;
        if (n === "input-mouse" || n === "input-tablet") return mouse;
        if (n === "input-keyboard") return keyboard;
        if (n === "input-gaming") return gamepad;
        if (n.startsWith("phone")) return phone;
        if (n === "computer") return laptop;
        if (n.indexOf("watch") >= 0) return watch;
        return bluetooth;
    }

    // PowerProfile enum value (0 saver, 1 balanced, 2 performance).
    function profile(p) {
        return p === 0 ? profileSaver : p === 2 ? profilePerformance : profileBalanced;
    }

    function volume(level, muted) {
        if (muted || level <= 0) return volumeOff;
        return level < 0.34 ? volumeLow : level < 0.67 ? volumeMedium : volumeHigh;
    }

    function micState(muted) { return muted ? micOff : mic; }

    // 0..1 signal strength → md-wifi_strength_1..4
    function wifi(strength) {
        const s = [0xF091F, 0xF0922, 0xF0925, 0xF0928];
        return g(s[Math.max(0, Math.min(3, Math.floor(strength * 4 - 0.001)))]);
    }

    // WMO weather code → md-weather_*
    function weather(code, day) {
        if (code === 0) return day === false ? g(0xF0594) : g(0xF0599);          // night / sunny
        if (code <= 2) return day === false ? g(0xF0F31) : g(0xF0595);           // night-/partly-cloudy
        if (code === 3) return g(0xF0590);                                         // cloudy
        if (code <= 48) return g(0xF0591);                                         // fog
        if (code <= 57 || (code >= 80 && code <= 82)) return g(0xF0597);           // rainy (drizzle, showers)
        if (code <= 67) return g(0xF0596);                                         // pouring
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return g(0xF0598); // snowy
        if (code >= 95) return g(0xF0593);                                         // lightning
        return g(0xF0590);
    }
}
