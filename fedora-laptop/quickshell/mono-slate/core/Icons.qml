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
