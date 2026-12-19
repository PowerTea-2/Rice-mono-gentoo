import QtQuick
import QtQuick.Window
import Quickshell
import qs.core
import qs.services

// Logic check for launcher search rows: the web search row (last row, or
// "?query" alone), its URL encoding and template handling, and that it stays
// out of commands and the empty query.
Window {
    width: 10; height: 10; visible: true

    function expect(cond, what) { if (!cond) throw new Error("launcher_check: " + what); }
    function last(rows) { return rows[rows.length - 1]; }

    Component.onCompleted: {
        Config.launcher.webSearch = "https://duckduckgo.com/?q=%s";

        const fire = Apps.search("firefox");
        expect(fire[0].kind === "app" && fire[0].entry.id === "firefox", "apps still come first");
        expect(last(fire).kind === "web" && last(fire).name === "firefox", "web search is the last row");
        expect(last(fire).detail === "Search the web · duckduckgo.com", "detail names the engine: " + last(fire).detail);

        const none = Apps.search("gentoo hyprland lua binds");
        expect(none.length === 1 && none[0].kind === "web", "nothing else matches: web is the first row");
        expect(none[0].url === "https://duckduckgo.com/?q=gentoo%20hyprland%20lua%20binds", "query is URL-encoded: " + none[0].url);

        const amp = Apps.search("?c++ & rust #1");
        expect(amp.length === 1 && amp[0].url === "https://duckduckgo.com/?q=c%2B%2B%20%26%20rust%20%231",
               "?query: only the web row, special characters encoded: " + (amp[0] || {}).url);
        expect(Apps.search("?").length === 0 && Apps.search("?   ").length === 0, "? alone: nothing to search yet");

        expect(Apps.search("").every(r => r.kind === "app"), "empty query: no web row");
        expect(Apps.search("f").every(r => r.kind !== "web"), "one letter: no web row");
        expect(Apps.search(">ls -la").every(r => r.kind !== "web"), "commands: no web row");
        expect(Apps.search("2+2")[0].kind === "calc", "calculator stays first");

        Config.launcher.webSearch = "https://www.google.com/search?q=%s&hl=en";
        const g = last(Apps.search("weather zagreb"));
        expect(g.url === "https://www.google.com/search?q=weather%20zagreb&hl=en" && g.detail.endsWith("· google.com"),
               "template with more after %s, www. dropped from the detail: " + g.url + " " + g.detail);

        Config.launcher.webSearch = "https://search.example/?q=";
        expect(last(Apps.search("abc")).url === "https://search.example/?q=abc", "no %s: query appended");

        Config.launcher.webSearch = "";
        expect(!Apps.webSearchOn && Apps.search("zzzz").length === 0 && Apps.search("?abc").length === 0, "empty template: off");
        Config.launcher.webSearch = "javascript:alert(1)//%s";
        expect(!Apps.webSearchOn && Apps.search("?abc").length === 0, "only http(s) templates");

        Config.launcher.webSearch = "https://duckduckgo.com/?q=%s";
        expect(Apps.activate(last(Apps.search("mono slate"))), "choosing the row closes the launcher");
        expect(JSON.stringify(Quickshell.lastDetached) === JSON.stringify(["xdg-open", "https://duckduckgo.com/?q=mono%20slate"]),
               "opens the URL with xdg-open: " + JSON.stringify(Quickshell.lastDetached));

        console.log("launcher_check OK");
    }
}
