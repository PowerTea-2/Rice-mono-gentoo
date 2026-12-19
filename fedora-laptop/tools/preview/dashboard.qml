import QtQuick
import QtQuick.Window
import qs.core
import qs.services
import qs.panels.dashboard

// Preview: dashboard panel. SECTION env var picks the section.
Window {
    width: 520
    height: 1000
    visible: true
    color: "#000"

    // Stand-in wallpaper: the laptop default, true black (OLED).
    Rectangle { anchors.fill: parent; color: "#000000" }

    Component.onCompleted: {
        ShellState.dashboardSection = previewQuery || "overview";
        ShellState.overlay = "dashboard";
        // Sensor values as reported by the live system audit.
        Sensors.raw = { cpuTemp: 48000, gpu_edge: 35000, gpu_junction: 41000, gpu_mem: 58000,
                        gpuPower: 21000000, gpuPowerCap: 317000000, gpuFan: 0, gpuFanMax: 6000,
                        gpuSclk: 1150000000, gpuMclk: 1258000000, nvmeTemp: 29900 };
        Sensors.cpuFreqAvg = 3120; Sensors.cpuFreqMax = 4458;
        Storage.mounts = [{ device: "/dev/nvme0n1p2", mount: "/", fstype: "btrfs", size: 639e9, used: 241e9, avail: 396e9 },
                          { device: "/dev/nvme0n1p1", mount: "/efi", fstype: "vfat", size: 4.29e9, used: 0.31e9, avail: 3.98e9 }];
        SystemInfo.zramAvailable = true; SystemInfo.zramOrig = 52e6; SystemInfo.zramCompr = 14e6; SystemInfo.zramUsed = 16e6;
        SystemInfo.zramAlgorithm = "zstd";
        SystemStats.gpuDevice = Qt.resolvedUrl("fakegpu").toString().replace("file://", "");
        Caffeine.active = true;
        const t0 = new Date(2026, 10, 30, 21, 40).getTime();
        Recordings.items = [
            { path: "/r/a.mp4", name: "Recording_2026-11-30_21-40-12_418.mp4", size: 48e6, time: t0 },
            { path: "/r/b.mp4", name: "Recording_2026-11-28_18-02-55_902.mp4", size: 1.3e9, time: t0 - 2.8 * 86400e3 },
        ];
        // Calendar: two vdir calendars around the mock clock date (30 Nov 2026).
        const d = n => { const t = new Date(2026, 10, 30); t.setDate(t.getDate() + n); return Qt.formatDate(t, "yyyyMMdd"); };
        Events.ingest(["X-MONO-FILE:" + Events.folder + "/personal/a.ics",
            "BEGIN:VEVENT", "UID:a", "SUMMARY:Standup", "DTSTART:" + d(0) + "T093000", "DURATION:PT15M",
            "RRULE:FREQ=WEEKLY;BYDAY=MO,WE,FR", "END:VEVENT",
            "BEGIN:VEVENT", "UID:b", "SUMMARY:Dentist", "LOCATION:Ilica 12", "DTSTART:" + d(0) + "T161500", "DTEND:" + d(0) + "T170000", "END:VEVENT",
            "X-MONO-FILE:" + Events.folder + "/family/b.ics",
            "BEGIN:VEVENT", "UID:c", "SUMMARY:Ski trip", "DTSTART;VALUE=DATE:" + d(9), "DTEND;VALUE=DATE:" + d(13), "END:VEVENT"].join("\n"));
        Config.display.nightLight = false;
        // Synthetic history so graphs have shape.
        const wave = (n, base, amp, f) => Array.from({ length: n }, (_, i) => Math.max(0, base + amp * Math.sin(i / f) + amp * 0.4 * Math.sin(i / 2.3)));
        SystemStats.cpuHistory = wave(60, 0.18, 0.1, 5);
        SystemStats.gpuHistory = wave(60, 0.3, 0.2, 7);
        SystemStats.memHistory = wave(60, 0.3, 0.01, 9);
        SystemStats.cpuCores = [0.12, 0.31, 0.08, 0.92, 0.22, 0.15, 0.05, 0.41, 0.18, 0.11, 0.27, 0.09];
        NetStats.rxHistory = wave(60, 400000, 300000, 4);
        NetStats.txHistory = wave(60, 40000, 30000, 6);
    }

    // Applied after the services' own file reads, which would overwrite them.
    Timer {
        interval: 400
        running: true
        onTriggered: {
            Power.governor = "powersave"; Power.epp = "balance_power"; Power.driver = "amd-pstate-epp";
            Power.scxState = "disabled"; Power.scxScheduler = "";
            Power.hypridleRunning = true;
            Power.idleSteps = [{ seconds: 60, action: "Dim" }, { seconds: 150, action: "Screen off" },
                               { seconds: 300, action: "Lock" }, { seconds: 900, action: "Suspend" }];
            SystemInfo.load = [0.42, 0.51, 0.47];
            SystemInfo.uptime = 11520;
            SystemInfo.hostname = "fedora";
            SystemInfo.distro = "Fedora Linux 45 (Workstation Edition)";
            SystemInfo.kernel = "6.18.4-300.fc45.x86_64";
            NetStats.rxRate = 612000; NetStats.txRate = 48000;
            // Laptop hardware as the services would find it.
            Power.profilesAvailable = true;
            Brightness.device = "amdgpu_bl1"; Brightness.max = 255; Brightness.raw = 92;
            Brightness.kbdDevice = "asus::kbd_backlight"; Brightness.kbdMax = 3; Brightness.kbdRaw = 1;
            Battery.history = Array.from({ length: 60 }, (_, i) => 0.82 - i * 0.003);
            if (previewQuery === "network") BluetoothStatus.scan(true);
        }
    }

    DashboardContent {
        anchors { top: parent.top; right: parent.right; topMargin: 20; rightMargin: 30 }
        maxHeight: 960
    }
}
