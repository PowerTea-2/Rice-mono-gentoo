pragma Singleton

import QtQuick
import Quickshell
import qs.core

// Weather via Open-Meteo (no API key). Off by default.
//
// Privacy: nothing is requested until enabled. The city you type is sent once
// to Open-Meteo's geocoding API to get coordinates; after that only the
// coordinates (rounded to 2 decimals, ~1 km) are sent, every
// `refreshMinutes`. No IP-based location lookup is used.
Singleton {
    id: root

    readonly property bool enabled: Config.weather.enabled && hasLocation
    readonly property bool hasLocation: Config.weather.place !== "" && Config.weather.latitude !== 0
    readonly property bool fahrenheit: Config.weather.units === "imperial"

    property bool loading: false
    property string error: ""
    property double updated: 0

    property real temperature: NaN
    property real feelsLike: NaN
    property int humidity: -1
    property real wind: NaN
    property int code: -1
    property bool isDay: true
    // [{ date, max, min, code }] for the next days (today first).
    property var daily: []

    readonly property string unit: fahrenheit ? "°F" : "°C"

    // WMO weather interpretation codes → label + Font Awesome glyph.
    function describe(c) {
        if (c === 0) return "Clear";
        if (c <= 2) return "Partly cloudy";
        if (c === 3) return "Overcast";
        if (c <= 48) return "Fog";
        if (c <= 57) return "Drizzle";
        if (c <= 67) return "Rain";
        if (c <= 77) return "Snow";
        if (c <= 82) return "Showers";
        if (c <= 86) return "Snow showers";
        if (c <= 99) return "Thunderstorm";
        return "—";
    }
    function glyph(c, day) {
        if (c === 0 || c === 1) return day === false ? "\uf186" : "\uf185";   // moon / sun
        if (c <= 48) return "\uf0c2";                                       // cloud
        if ((c >= 71 && c <= 77) || c === 85 || c === 86) return "\uf2dc";   // snowflake
        if (c >= 95) return "\uf0e7";                                       // bolt
        return "\uf0e9";                                                    // umbrella: drizzle, rain, showers
    }

    // Resolve a place name to coordinates (one request) and store them.
    function setPlace(name: string) {
        name = name.trim();
        if (name === "") {
            Config.weather.place = "";
            Config.weather.latitude = 0;
            Config.weather.longitude = 0;
            return;
        }
        error = "";
        loading = true;
        const x = new XMLHttpRequest();
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return;
            loading = false;
            try {
                const r = JSON.parse(x.responseText).results;
                if (!r || r.length === 0) { error = "Place not found"; return; }
                const p = r[0];
                Config.weather.place = [p.name, p.admin1, p.country_code].filter(s => s).join(", ");
                Config.weather.latitude = Math.round(p.latitude * 100) / 100;
                Config.weather.longitude = Math.round(p.longitude * 100) / 100;
                refresh();
            } catch (e) {
                error = x.status === 0 ? "No connection" : "Lookup failed";
            }
        };
        x.open("GET", "https://geocoding-api.open-meteo.com/v1/search?count=1&format=json&name=" + encodeURIComponent(name));
        x.send();
    }

    function refresh() {
        if (!enabled || loading) return;
        loading = true;
        const q = [
            `latitude=${Config.weather.latitude}`,
            `longitude=${Config.weather.longitude}`,
            "current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,is_day",
            "daily=weather_code,temperature_2m_max,temperature_2m_min",
            "forecast_days=4",
            "timezone=auto",
            fahrenheit ? "temperature_unit=fahrenheit&wind_speed_unit=mph" : "wind_speed_unit=kmh",
        ].join("&");
        const x = new XMLHttpRequest();
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE) return;
            loading = false;
            try {
                const d = JSON.parse(x.responseText);
                const c = d.current;
                temperature = c.temperature_2m;
                feelsLike = c.apparent_temperature;
                humidity = c.relative_humidity_2m;
                wind = c.wind_speed_10m;
                code = c.weather_code;
                isDay = c.is_day === 1;
                daily = d.daily.time.map((t, i) => ({
                    date: t, code: d.daily.weather_code[i],
                    max: d.daily.temperature_2m_max[i], min: d.daily.temperature_2m_min[i],
                }));
                updated = Date.now();
                error = "";
            } catch (e) {
                error = x.status === 0 ? "No connection" : "Weather unavailable";
            }
        };
        x.open("GET", "https://api.open-meteo.com/v1/forecast?" + q);
        x.send();
    }

    onEnabledChanged: if (enabled) refresh()
    onFahrenheitChanged: refresh()

    Timer {
        interval: Math.max(10, Config.weather.refreshMinutes) * 60000
        running: root.enabled
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
