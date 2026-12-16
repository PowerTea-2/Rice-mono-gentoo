"""Stand-ins for what the logout greeter, ksplashqml and the SDDM greeter
give the MONO SLATE global theme and login theme.

Same names, types and values as the real objects: kcoreaddons' KUser,
plasma-workspace's SessionsModel and logout greeter context (shutdowndlg.cpp,
6.7), SDDM's GreeterProxy, UserModel, SessionModel, KeyboardModel and
ThemeConfig (sddm da0b64d8). Calls are recorded in .calls.
"""
from PySide6.QtCore import (Property, QAbstractListModel, QModelIndex, QObject, QSettings, QUrl, Qt,
                            Signal, Slot)
from PySide6.QtQml import QQmlPropertyMap, qmlRegisterType

ROOT = QModelIndex()

# KWorkSpace::ShutdownType
SHUTDOWN_TYPES = {
    "ShutdownTypeDefault": -1,
    "ShutdownTypeNone": 0,
    "ShutdownTypeReboot": 1,
    "ShutdownTypeHalt": 2,
    "ShutdownTypeLogout": 3,
}

# The root signals the logout greeter connects by name.
LOGOUT_SIGNALS = [
    "logoutRequested", "haltRequested", "haltUpdateRequested", "suspendRequested", "rebootRequested",
    "rebootRequested2", "rebootUpdateRequested", "cancelRequested", "lockScreenRequested",
    "cancelSoftwareUpdateRequested",
]


def property_map(parent, values: dict) -> QQmlPropertyMap:
    m = QQmlPropertyMap(parent)
    for k, v in values.items():
        m.insert(k, v)
    return m


# ── org.kde.coreaddons ───────────────────────────────────────────────────
class KUser(QObject):
    """KUserProxy. Neutral sample values, never the real account."""
    nameChanged = Signal()
    faceIconUrlChanged = Signal()

    @Property(str, notify=nameChanged)
    def fullName(self):
        return "Sample User"

    @Property(str, notify=nameChanged)
    def loginName(self):
        return "user"

    @Property(QUrl, notify=faceIconUrlChanged)
    def faceIconUrl(self):
        return QUrl()

    @Property(str, constant=True)
    def os(self):
        return "Gentoo Linux"

    @Property(str, constant=True)
    def host(self):
        return "gentoo"


# ── org.kde.plasma.private.sessions ──────────────────────────────────────
class SessionsModel(QAbstractListModel):
    """Other logged-in sessions; OTHERS is set by the scene."""
    OTHERS = 0

    countChanged = Signal()
    includeUnusedSessionsChanged = Signal()
    includeOwnSessionChanged = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._unused = True
        self._own = True

    def rowCount(self, parent=ROOT):
        return 0 if parent.isValid() else SessionsModel.OTHERS

    def data(self, index, role=Qt.ItemDataRole.DisplayRole):
        return None

    def _count(self):
        return self.rowCount()

    count = Property(int, _count, notify=countChanged)

    def _get_unused(self):
        return self._unused

    def _set_unused(self, v):
        self._unused = v
        self.includeUnusedSessionsChanged.emit()

    includeUnusedSessions = Property(bool, _get_unused, _set_unused, notify=includeUnusedSessionsChanged)

    def _get_own(self):
        return self._own

    def _set_own(self, v):
        self._own = v
        self.includeOwnSessionChanged.emit()

    includeOwnSession = Property(bool, _get_own, _set_own, notify=includeOwnSessionChanged)


def register():
    qmlRegisterType(KUser, "org.kde.coreaddons", 1, 0, "KUser")
    qmlRegisterType(SessionsModel, "org.kde.plasma.private.sessions", 2, 0, "SessionsModel")


# ── SDDM ─────────────────────────────────────────────────────────────────
class GreeterProxy(QObject):
    hostNameChanged = Signal(str)
    canPowerOffChanged = Signal(bool)
    canRebootChanged = Signal(bool)
    canSuspendChanged = Signal(bool)
    canHibernateChanged = Signal(bool)
    canHybridSleepChanged = Signal(bool)
    informationMessage = Signal(str, arguments=["message"])
    loginFailed = Signal()
    loginSucceeded = Signal()

    def __init__(self, host="gentoo", power=True, reboot=True, suspend=True, hibernate=False, parent=None):
        super().__init__(parent)
        self._host = host
        self._can = {"powerOff": power, "reboot": reboot, "suspend": suspend, "hibernate": hibernate}
        self.calls = []

    @Property(str, notify=hostNameChanged)
    def hostName(self):
        return self._host

    @Property(bool, notify=canPowerOffChanged)
    def canPowerOff(self):
        return self._can["powerOff"]

    @Property(bool, notify=canRebootChanged)
    def canReboot(self):
        return self._can["reboot"]

    @Property(bool, notify=canSuspendChanged)
    def canSuspend(self):
        return self._can["suspend"]

    @Property(bool, notify=canHibernateChanged)
    def canHibernate(self):
        return self._can["hibernate"]

    @Property(bool, notify=canHybridSleepChanged)
    def canHybridSleep(self):
        return False

    @Slot()
    def powerOff(self):
        self.calls.append(("powerOff",))

    @Slot()
    def reboot(self):
        self.calls.append(("reboot",))

    @Slot()
    def suspend(self):
        self.calls.append(("suspend",))

    @Slot()
    def hibernate(self):
        self.calls.append(("hibernate",))

    @Slot()
    def hybridSleep(self):
        self.calls.append(("hybridSleep",))

    @Slot(str, str, int)
    def login(self, user, password, session):
        self.calls.append(("login", user, password, session))


class _ListModel(QAbstractListModel):
    NAMES: list = []

    def __init__(self, rows, last_index, parent=None):
        super().__init__(parent)
        self._rows = [dict(r) for r in rows]
        self._last = last_index

    def rowCount(self, parent=ROOT):
        return 0 if parent.isValid() else len(self._rows)

    def roleNames(self):
        return {int(Qt.ItemDataRole.UserRole) + 1 + i: n.encode() for i, n in enumerate(self.NAMES)}

    def data(self, index, role=Qt.ItemDataRole.DisplayRole):
        if not index.isValid() or index.row() >= len(self._rows):
            return None
        i = role - int(Qt.ItemDataRole.UserRole) - 1
        return self._rows[index.row()].get(self.NAMES[i], "") if 0 <= i < len(self.NAMES) else None

    @Property(int, constant=True)
    def lastIndex(self):
        return self._last

    @Property(int, constant=True)
    def count(self):
        return len(self._rows)


class UserModel(_ListModel):
    NAMES = ["name", "realName", "homeDir", "icon", "needsPassword"]

    def __init__(self, rows, last_index=0, last_user="", parent=None):
        super().__init__(rows, last_index, parent)
        self._last_user = last_user

    @Property(str, constant=True)
    def lastUser(self):
        return self._last_user

    @Property(int, constant=True)
    def disableAvatarsThreshold(self):
        return 7

    @Property(bool, constant=True)
    def containsAllUsers(self):
        return True


class SessionModel(_ListModel):
    NAMES = ["directory", "file", "type", "name", "exec", "comment"]


class KeyboardLayout(QObject):
    def __init__(self, short, long, parent=None):
        super().__init__(parent)
        self._short = short
        self._long = long

    @Property(str, constant=True)
    def shortName(self):
        return self._short

    @Property(str, constant=True)
    def longName(self):
        return self._long


class KeyboardModel(QObject):
    numLockStateChanged = Signal()
    capsLockStateChanged = Signal()
    currentLayoutChanged = Signal()
    layoutsChanged = Signal()

    def __init__(self, layouts, caps=False, parent=None):
        super().__init__(parent)
        self._layouts = [KeyboardLayout(s, n, self) for s, n in layouts]
        self._current = 0
        self._caps = caps
        self._num = False

    def _get_num(self):
        return self._num

    def _set_num(self, v):
        self._num = v
        self.numLockStateChanged.emit()

    numLock = Property(bool, _get_num, _set_num, notify=numLockStateChanged)

    def _get_caps(self):
        return self._caps

    def _set_caps(self, v):
        self._caps = v
        self.capsLockStateChanged.emit()

    capsLock = Property(bool, _get_caps, _set_caps, notify=capsLockStateChanged)

    def _get_current(self):
        return self._current

    def _set_current(self, v):
        self._current = v
        self.currentLayoutChanged.emit()

    currentLayout = Property(int, _get_current, _set_current, notify=currentLayoutChanged)

    @Property("QVariantList", notify=layoutsChanged)
    def layouts(self):
        return list(self._layouts)

    @Property(bool, constant=True)
    def enabled(self):
        return True


class ThemeConfig(QObject):
    """theme.conf, then non-empty values from theme.conf.user, read with
    QSettings as SDDM does ([General] keys are bare names)."""

    def __init__(self, path, parent=None):
        super().__init__(parent)
        main = QSettings(str(path), QSettings.Format.IniFormat)
        user = QSettings(str(path) + ".user", QSettings.Format.IniFormat)
        self.values = {k: main.value(k) for k in main.allKeys()}
        for k in user.allKeys():
            if self._string(user.value(k)) != "":
                self.values[k] = user.value(k)

    @staticmethod
    def _string(v):
        # QVariant::toString(): a list (a value with commas) only converts
        # when it has one item.
        if isinstance(v, list):
            return v[0] if len(v) == 1 else ""
        return "" if v is None else str(v)

    @Slot(str, result=str)
    def stringValue(self, key):
        return self._string(self.values.get(key))

    @Slot(str, result=bool)
    def boolValue(self, key):
        return self._string(self.values.get(key)).lower() in ("true", "1")

    @Slot(str, result=int)
    def intValue(self, key):
        try:
            return int(self._string(self.values.get(key)))
        except ValueError:
            return 0

    @Slot(str, result=float)
    def realValue(self, key):
        try:
            return float(self._string(self.values.get(key)))
        except ValueError:
            return 0.0
