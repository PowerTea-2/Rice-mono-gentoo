pragma Singleton
import QtQml
// Mock: a handful of plain objects shaped like DesktopEntry.
QtObject {
    function mk(id, name, generic, icon, comment, terminal, keywords) {
        return { id, name, genericName: generic, icon, comment, runInTerminal: !!terminal, noDisplay: false,
                 keywords: keywords || [], command: [id], workingDirectory: "",
                 execute() { console.log("[mock] execute", id); } };
    }
    property var applications: ({ values: [
        mk("com.mitchellh.ghostty", "Ghostty", "Terminal Emulator", "ghostty", "A fast terminal", false, ["shell", "terminal"]),
        mk("thunar", "Thunar File Manager", "File Manager", "thunar", "Browse the filesystem", false, ["files", "folder"]),
        mk("firefox", "Firefox", "Web Browser", "firefox", "Browse the web", false, ["internet", "web"]),
        mk("org.pulseaudio.pavucontrol", "Volume Control", "", "pavucontrol", "Adjust the volume level", false, ["sound", "audio"]),
        mk("steam", "Steam", "", "steam", "Application for managing and playing games", false, ["games"]),
        mk("gimp", "GNU Image Manipulation Program", "Image Editor", "gimp", "Create images and edit photographs", false),
        mk("qalculate-gtk", "Qalculate!", "Calculator", "qalculate", "Powerful and easy to use calculator", false),
        mk("nvim", "Neovim", "Text Editor", "nvim", "Edit text files", true, ["vim", "editor"]),
        mk("btop", "btop++", "System Monitor", "btop", "Resource monitor", true),
        mk("mpv", "mpv Media Player", "Multimedia player", "mpv", "Play movies and songs", false, ["video"]),
    ] })
}
