#!/usr/bin/env python3
"""Offscreen render of MONO SLATE components against mock Quickshell modules.

Development aid only: it validates that the QML loads under a recent Qt and
produces a screenshot for design review. It does NOT exercise real Quickshell,
Hyprland, PipeWire or NetworkManager behaviour.

usage: render.py <preview.qml> <out.png> [width height]
"""
import os, re, shutil, sys, tempfile
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ["QML_XHR_ALLOW_FILE_READ"] = "1"

from PySide6.QtCore import Property, QObject, QTimer, QUrl, Signal
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine, qmlRegisterType
from PySide6.QtQuick import QQuickWindow
import shiboken6


class UPowerBase(QObject):
    """Base of the UPower mock (mocks/Quickshell/Services/UPower/UPower.qml).
    QML can't declare a property named `onBattery` (it parses as a signal
    handler), so the one property Quickshell's UPower has by that name
    lives here. Checks flip it from JS: `UPower.onBattery = false`."""

    onBatteryChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._on_battery = True

    def _get_on_battery(self):
        return self._on_battery

    def _set_on_battery(self, value):
        if value != self._on_battery:
            self._on_battery = value
            self.onBatteryChanged.emit()

    onBattery = Property(bool, _get_on_battery, _set_on_battery, notify=onBatteryChanged)

HERE = Path(__file__).resolve().parent
SHELL = HERE.parent.parent / "quickshell" / "mono-slate"


def stage() -> Path:
    """Mirror the shell into <tmp>/qs/** with generated qmldir files,
    emulating Quickshell's `import qs.<dir>` resolution."""
    root = Path(tempfile.mkdtemp(prefix="msl-preview-"))
    for d in [p for p in SHELL.rglob("*") if p.is_dir()] + [SHELL]:
        rel = d.relative_to(SHELL)
        if not any(d.glob("*.qml")):
            continue
        dst = root / "qs" / rel
        dst.mkdir(parents=True, exist_ok=True)
        mod = ".".join(("qs",) + rel.parts)
        lines = [f"module {mod}"]
        for f in sorted(d.glob("*.js")):
            shutil.copy(f, dst / f.name)
        for f in sorted(d.glob("*.qml")):
            shutil.copy(f, dst / f.name)
            singleton = re.search(r"^pragma Singleton", f.read_text(), re.M)
            lines.append(f"{'singleton ' if singleton else ''}{f.stem} 1.0 {f.name}")
        (dst / "qmldir").write_text("\n".join(lines) + "\n")
    return root


def main():
    qml, out = sys.argv[1], sys.argv[2]
    app = QGuiApplication(sys.argv)
    qmlRegisterType(UPowerBase, "MonoSlatePreview", 1, 0, "UPowerBase")
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(HERE / "mocks"))
    engine.addImportPath(str(stage()))
    errors = []
    engine.warnings.connect(lambda ws: errors.extend(w.toString() for w in ws))
    engine.rootContext().setContextProperty("previewQuery", os.environ.get("QUERY", ""))
    engine.load(QUrl.fromLocalFile(str(Path(qml).resolve())))
    if not engine.rootObjects():
        print("\n".join(errors) or "load failed", file=sys.stderr)
        sys.exit(1)
    obj = engine.rootObjects()[0]
    win = shiboken6.wrapInstance(shiboken6.getCppPointer(obj)[0], QQuickWindow)

    # A check can name warnings it causes on purpose (expectedWarnings:
    # substrings); every other warning fails the run.
    expected = obj.property("expectedWarnings") or []
    if hasattr(expected, "toVariant"):
        expected = expected.toVariant()

    def shoot():
        img = win.grabWindow()
        img.setDevicePixelRatio(1)
        img.save(out)
        errors[:] = [e for e in errors if not any(x in e for x in expected)]
        for e in errors:
            print("QML:", e, file=sys.stderr)
        app.exit(2 if errors else 0)

    # Logic checks that sample animations need longer (GRAB_MS).
    QTimer.singleShot(int(os.environ.get("GRAB_MS", "2500")), shoot)
    sys.exit(app.exec())


if __name__ == "__main__":
    main()
