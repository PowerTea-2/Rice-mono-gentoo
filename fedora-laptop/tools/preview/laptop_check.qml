import QtQuick
import QtQuick.Window
import Quickshell.Bluetooth
import Quickshell.Networking
import Quickshell.Services.UPower
import qs.core
import qs.services
import qs.panels.dashboard
import qs.panels.surface

// Logic check for the laptop services: battery states and warnings (and the
// island they raise, held back while a panel is open), perceptual backlight
// steps and clamps, keyboard backlight steps, power profiles, Bluetooth
// actions, the Wi-Fi password flow and the idle timeline labels.
Window {
    id: win

    width: 600
    height: 900
    visible: true

    function expect(cond, what) { if (!cond) throw new Error("laptop_check: " + what); }
    function near(a, b, eps) { return Math.abs(a - b) <= (eps === undefined ? 1e-6 : eps); }

    NetworkSection {
        id: network
        width: 460
        property int released: 0
        onFocusReleased: released++
    }

    property int step: 0
    readonly property var steps: [
        { wait: 300, run: () => {
            Config.animation.enabled = false;
            IslandState.armed = true;
            Config.osd.timeout = 5000;

            // ── Battery: readings ──────────────────────────────────────────
            expect(Battery.available, "battery found");
            expect(Battery.percent === 64 && near(Battery.fraction, 0.64), "64 %: " + Battery.percent);
            expect(!Battery.plugged && !Battery.charging && !Battery.low, "on battery, not low");
            expect(Battery.timeLabel === "2 h 30 min left", "time left: " + Battery.timeLabel);
            expect(Battery.health === 92, "health from the physical battery: " + Battery.health);
            expect(Battery.stateLabel === "ON BATTERY", "state label: " + Battery.stateLabel);
            expect(Battery.formatTime(0) === "" && Battery.formatTime(2700) === "45 min"
                   && Battery.formatTime(3900) === "1 h 05 min", "time format");

            // ── Battery: plug in ───────────────────────────────────────────
            Battery.armed = true;
            UPower.battery.state = UPowerDeviceState.Charging;
            UPower.battery.timeToFull = 2460;
            UPower.onBattery = false;
            expect(Battery.plugged && Battery.charging && Battery.event === "plug", "plugged: " + Battery.event);
            expect(IslandState.kind === "battery", "plugging in shows the island: " + IslandState.kind);
            expect(Battery.timeLabel === "41 min to full", "time to full: " + Battery.timeLabel);
            expect(Battery.stateLabel === "CHARGING", "charging label");

            // Held at a charge limit: plugged, not charging.
            UPower.battery.state = UPowerDeviceState.PendingCharge;
            expect(Battery.holding && Battery.stateLabel === "PLUGGED IN", "holding below a limit");
            IslandState.clear();

            // ── Battery: low and critical, once per discharge ──────────────
            UPower.battery.state = UPowerDeviceState.Discharging;
            UPower.onBattery = true;
            expect(Battery.event === "unplug" && IslandState.kind === "battery", "unplugging shows the island");
            IslandState.clear();
            UPower.battery.percentage = 0.15;
            expect(Battery.low && Battery.event === "low" && IslandState.kind === "battery", "low at 15 %");
            expect(IslandState.holdTime === 4000, "low holds 4 s: " + IslandState.holdTime);
            IslandState.clear();
            UPower.battery.percentage = 0.14;
            UPower.battery.percentage = 0.16;
            UPower.battery.percentage = 0.13;
            expect(IslandState.kind === "", "low warns once per discharge");
            UPower.battery.percentage = 0.05;
            expect(Battery.critical && Battery.event === "critical", "critical at 5 %");
            expect(IslandState.holdTime === 8000, "critical holds 8 s: " + IslandState.holdTime);
            IslandState.clear();

            // A warning waits for an open panel to close.
            UPower.onBattery = false;
            UPower.battery.percentage = 0.40;
            UPower.onBattery = true;
            IslandState.clear();
            ShellState.showDashboard("overview");
            UPower.battery.percentage = 0.12;
            expect(Battery.event === "low" && IslandState.kind === "" && IslandState.deferred === "battery",
                   "held back while the dashboard is open");
            ShellState.closeOverlay();
            expect(IslandState.kind === "battery" && IslandState.deferred === "", "shown once it closes");
            IslandState.clear();
            // Plugging in drops a held-back warning.
            ShellState.showDashboard("overview");
            UPower.battery.percentage = 0.04;
            expect(IslandState.deferred === "battery", "critical held back");
            UPower.onBattery = false;
            ShellState.closeOverlay();
            expect(IslandState.deferred === "" && IslandState.kind === "", "plugged in meanwhile: nothing to show");
            // Level popups off: plug events follow the switch, warnings don't.
            Config.osd.enabled = false;
            expect(Battery.event === "plug" && !IslandState.show("battery"), "plug events follow the level-popup switch");
            Battery.raise("low");
            expect(IslandState.kind === "battery", "warnings show with level popups off");
            Config.osd.enabled = true;
            IslandState.clear();
            UPower.battery.percentage = 0.64;
            UPower.onBattery = true;
            IslandState.clear();

            // ── Screen backlight ───────────────────────────────────────────
            expect(!Brightness.available, "no backlight until found");
            Brightness.device = "amdgpu_bl1";
            Brightness.max = 255;
            Brightness.raw = 92;
            expect(near(Brightness.level, Math.sqrt(92 / 255)), "perceptual level: " + Brightness.level);
            Brightness.stepScreen(1);
            expect(Brightness.raw === 108, "up one step lands on 65 %: raw " + Brightness.raw);
            expect(Math.round(Brightness.level * 100) === 65, "65 %: " + Brightness.level);
            expect(IslandState.kind === "brightness", "a step shows the island: " + IslandState.kind);
            Brightness.stepScreen(-1);
            Brightness.stepScreen(-1);
            expect(Math.round(Brightness.level * 100) === 55, "two down: 55 %: " + Brightness.level);
            Brightness.setLevel(0);
            expect(Brightness.raw === 1, "never off: raw " + Brightness.raw);
            Brightness.stepScreen(-1);
            expect(Brightness.raw === 1, "nothing below the floor: raw " + Brightness.raw);
            Brightness.stepScreen(1);
            expect(Brightness.raw > 1, "up from the floor moves: raw " + Brightness.raw);
            Brightness.setLevel(1);
            expect(Brightness.raw === 255, "full: raw " + Brightness.raw);
            Brightness.stepScreen(1);
            expect(Brightness.raw === 255, "nothing above full");
            // Small panels (few raw steps) still move every press.
            Brightness.max = 10;
            Brightness.raw = 1;
            for (let i = 0; i < 3; i++) {
                const before = Brightness.raw;
                Brightness.stepScreen(1);
                expect(Brightness.raw > before, "press " + i + " moves a 10-step panel: " + Brightness.raw);
            }
            Brightness.max = 255;
            // The write goes through logind, brightnessctl as fallback.
            const cmd = Brightness.writeCommand("backlight", "amdgpu_bl1", 108);
            expect(cmd[2].indexOf("org.freedesktop.login1.Session SetBrightness ssu") >= 0
                   && cmd[2].indexOf("|| brightnessctl") > 0, "logind write, brightnessctl fallback");
            expect(cmd.slice(3).join(" ") === "sh backlight amdgpu_bl1 108", "arguments passed, not spliced: " + cmd.slice(3));
            IslandState.clear();

            // ── Keyboard backlight ─────────────────────────────────────────
            Brightness.kbdDevice = "asus::kbd_backlight";
            Brightness.kbdMax = 3;
            Brightness.kbdRaw = 1;
            Brightness.stepKbd(1);
            expect(Brightness.kbdRaw === 2 && IslandState.kind === "kbd", "kbd up: " + Brightness.kbdRaw);
            Brightness.setKbd(9);
            expect(Brightness.kbdRaw === 3, "kbd clamps to its max");
            Brightness.cycleKbd();
            expect(Brightness.kbdRaw === 0, "cycle wraps to off");
            Brightness.stepKbd(-1);
            expect(Brightness.kbdRaw === 0, "nothing below off");
            IslandState.clear();

            // ── Power profiles ─────────────────────────────────────────────
            expect(!Profiles.available && Profiles.current === -1, "no daemon: untouched");
            Profiles.toggleSaver();
            expect(PowerProfiles.profile === PowerProfile.Balanced, "no daemon: no change");
            Power.profilesAvailable = true;
            expect(Profiles.current === PowerProfile.Balanced, "balanced: " + Profiles.current);
            expect(Profiles.choices.length === 3, "performance offered");
            Profiles.toggleSaver();
            expect(Profiles.saver && PowerProfiles.profile === PowerProfile.PowerSaver, "saver on");
            expect(IslandState.kind === "", "not settled yet: no island");
        } },
        { wait: 1700, run: () => {
            expect(Profiles.settled, "settled after the daemon has been up a while");
            Profiles.toggleSaver();
            expect(Profiles.current === PowerProfile.Balanced && IslandState.kind === "profile", "saver off: island");
            Profiles.cycle();
            Profiles.cycle();
            expect(Profiles.current === PowerProfile.PowerSaver, "cycle wraps: " + Profiles.current);
            PowerProfiles.hasPerformanceProfile = false;
            Profiles.set(PowerProfile.Performance);
            expect(Profiles.current === PowerProfile.PowerSaver, "no performance profile: refused");
            expect(Profiles.choices.length === 2, "two choices without performance");
            PowerProfiles.degradationReason = PerformanceDegradationReason.LapDetected;
            expect(Profiles.degraded === "ON LAP", "degraded reason");
            IslandState.clear();

            // ── Bluetooth ──────────────────────────────────────────────────
            const bt = Bluetooth;
            expect(BluetoothStatus.available && BluetoothStatus.enabled, "adapter on");
            expect(BluetoothStatus.label === "Studio Headphones", "label names the one connected: " + BluetoothStatus.label);
            expect(BluetoothStatus.paired.length === 2 && BluetoothStatus.paired[0] === bt.headphones,
                   "paired, connected first");
            expect(BluetoothStatus.nearby.length === 2, "two unpaired in range");
            BluetoothStatus.activate(bt.mouse);
            expect(bt.mouse.connected && BluetoothStatus.label === "2 CONNECTED", "connect a paired one");
            BluetoothStatus.activate(bt.headphones);
            expect(!bt.headphones.connected, "disconnect a connected one");
            BluetoothStatus.activate(bt.speaker);
            expect(bt.speaker.paired && bt.speaker.trusted && bt.speaker.connected && BluetoothStatus.pairing === null,
                   "pair a new one, then connect");
            BluetoothStatus.forget(bt.speaker);
            expect(!bt.speaker.paired, "forget");
            BluetoothStatus.scan(true);
            expect(BluetoothStatus.scanning && BluetoothStatus.scanOwned, "scan");
            ShellState.showDashboard("network");
            ShellState.closeOverlay();
            expect(!BluetoothStatus.scanning, "scan stops with the dashboard");
            BluetoothStatus.setEnabled(false);
            expect(!BluetoothStatus.enabled && BluetoothStatus.label === "OFF", "off");
            BluetoothStatus.activate(bt.mouse);
            expect(bt.mouse.connected, "no actions while off");
            BluetoothStatus.setEnabled(true);

            // ── Wi-Fi password ─────────────────────────────────────────────
            const guest = Networking.guest;
            network.askPassword(guest);
            expect(network.pskNetwork === guest, "an unknown WPA2 network asks for its password");
            guest.connectWithPsk("wrong-password");
            expect(network.pskError === "WRONG PASSWORD", "wrong password reported: " + network.pskError);
            guest.connectWithPsk("correct horse");
            expect(guest.connected && network.pskNetwork === null && network.released === 1,
                   "joined: prompt closes, keyboard goes back to the dashboard");
            network.askPassword(Networking.neighbour);
            network.closePassword();
            expect(network.pskNetwork === null && network.released === 2, "Esc closes the prompt");
            ShellState.showDashboard("network");
            expect(Networking.wifi.scannerEnabled, "scanning while the list is on screen");
            ShellState.closeOverlay();
            expect(!Networking.wifi.scannerEnabled, "not while closed");

            // ── Idle timeline labels ───────────────────────────────────────
            expect(Power.describeIdle({ seconds: 45 }) === "45 s", "45 s");
            expect(Power.describeIdle({ seconds: 60 }) === "1 min", "1 min");
            expect(Power.describeIdle({ seconds: 150 }) === "2.5 min", "2.5 min: " + Power.describeIdle({ seconds: 150 }));

            console.log("laptop_check: ok");
        } }
    ]

    Timer {
        id: runner
        interval: win.steps[0].wait
        running: true
        onTriggered: {
            win.steps[win.step].run();
            win.step++;
            if (win.step < win.steps.length) {
                interval = win.steps[win.step].wait;
                restart();
            }
        }
    }
}
