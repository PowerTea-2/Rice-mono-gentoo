"""Stand-ins for the Plasma QML modules the MONO SLATE plasmoids and window
switcher import.

Only what they use is mocked, with the same names, types and enum values as
the real modules (plasma-workspace, libplasma, kirigami, libksysguard, kwin
6.7). Pure-QML mocks live in mocks/*.qml; the ones that need
attached properties, models or enums are here.
"""
from enum import IntEnum
from pathlib import Path

from PySide6.QtCore import (Property, QAbstractListModel, QDate, QEnum, QModelIndex, QObject, QRect,
                            Qt, QUrl, Signal, Slot)
from PySide6.QtGui import QColor, QFont
from PySide6.QtQml import (ListProperty, QmlAttached, QmlUncreatable, QQmlPropertyMap,
                           qmlRegisterSingletonInstance, qmlRegisterSingletonType, qmlRegisterType,
                           qmlRegisterUncreatableType)

HERE = Path(__file__).resolve().parent
ROOT = QModelIndex()


# ── org.kde.plasma.plasmoid ──────────────────────────────────────────────
class Action(QObject):
    """What internalAction() returns."""
    def __init__(self, text, parent=None):
        super().__init__(parent)
        self._text = text
        self.triggered_count = 0

    @Property(str, constant=True)
    def text(self):
        return self._text

    @Property(bool, constant=True)
    def enabled(self):
        return True

    @Slot()
    def trigger(self):
        self.triggered_count += 1


class Containment(QObject):
    def __init__(self, parent=None):
        super().__init__(parent)

    @Property(QRect, constant=True)
    def screenGeometry(self):
        return QRect(0, 0, 1920, 1080)


class Applet(QObject):
    """Plasma::Applet as seen through the Plasmoid attached property."""
    def __init__(self, title, config: dict, parent=None):
        super().__init__(parent)
        self._title = title
        self._config = QQmlPropertyMap(self)
        for k, v in config.items():
            self._config.insert(k, v)
        self._actions = []
        self._containment = Containment(self)
        self._internal = {"configure": Action("Configure…", self)}

    def _append(self, obj):
        self._actions.append(obj)

    def _at(self, i):
        return self._actions[i]

    def _count(self):
        return len(self._actions)

    def _clear(self):
        self._actions.clear()

    contextualActions = ListProperty(QObject, append=_append, at=_at, count=_count, clear=_clear)

    @Property(QObject, constant=True)
    def configuration(self):
        return self._config

    @Property(str, constant=True)
    def title(self):
        return self._title

    @Property(int, constant=True)
    def formFactor(self):
        return 2  # Horizontal

    @Property(QObject, constant=True)
    def containment(self):
        return self._containment

    @Slot(str, result=QObject)
    def internalAction(self, name):
        return self._internal.get(name)


CURRENT_APPLET = None


@QmlUncreatable("attached only")
@QmlAttached(Applet)
class Plasmoid(QObject):
    @staticmethod
    def qmlAttachedProperties(cls, obj):
        return CURRENT_APPLET


# ── org.kde.kirigami ─────────────────────────────────────────────────────
class ThemeAttached(QObject):
    changed = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._colorSet = 0
        self._inherit = True

    def _get_cs(self):
        return self._colorSet

    def _set_cs(self, v):
        self._colorSet = v

    colorSet = Property(int, _get_cs, _set_cs, notify=changed)

    def _get_inh(self):
        return self._inherit

    def _set_inh(self, v):
        self._inherit = v

    inherit = Property(bool, _get_inh, _set_inh, notify=changed)

    @Property(QColor, constant=True)
    def textColor(self):
        return QColor("#eeeeee")

    @Property(QColor, constant=True)
    def backgroundColor(self):
        return QColor("#171717")

    @Property(QFont, constant=True)
    def defaultFont(self):
        return QFont(FONTS["sans"], 10)

    @Property(QFont, constant=True)
    def fixedWidthFont(self):
        return QFont(FONTS["mono"], 10)


FONTS = {"sans": "Noto Sans", "mono": "Space Mono"}


@QmlUncreatable("attached only")
@QmlAttached(ThemeAttached)
class Theme(QObject):
    @QEnum
    class ColorSet(IntEnum):
        View = 0
        Window = 1
        Button = 2
        Selection = 3
        Tooltip = 4
        Complementary = 5
        Header = 6

    @staticmethod
    def qmlAttachedProperties(cls, obj):
        return ThemeAttached(obj)


# ── org.kde.taskmanager ──────────────────────────────────────────────────
ROLE_NAMES = [
    "AppId", "AppName", "GenericName", "LauncherUrl", "LauncherUrlWithoutIcon", "WinIdList",
    "MimeType", "MimeData", "IsWindow", "IsStartup", "IsLauncher", "HasLauncher", "IsGroupParent",
    "ChildCount", "IsGroupable", "IsActive", "IsClosable", "IsMovable", "IsResizable",
    "IsMaximizable", "IsMaximized", "IsMinimizable", "IsMinimized", "IsKeepAbove", "IsKeepBelow",
    "IsFullScreenable", "IsFullScreen", "IsShadeable", "IsShaded", "IsVirtualDesktopsChangeable",
    "VirtualDesktops", "IsOnAllVirtualDesktops", "Geometry", "ScreenGeometry", "Activities",
    "IsDemandingAttention", "SkipTaskbar", "SkipPager",
]
ROLES = {name: int(Qt.ItemDataRole.UserRole) + 1 + i for i, name in enumerate(ROLE_NAMES)}


class AbstractTasksModel(QObject):
    # Same order as libtaskmanager's AdditionalRoles, from Qt::UserRole + 1.
    AdditionalRoles = QEnum(IntEnum("AdditionalRoles", ROLES))


class TasksModel(QAbstractListModel):
    """Rows are dicts {role name: value}; "display" is Qt::DisplayRole."""
    countChanged = Signal()
    activeTaskChanged = Signal()
    settingsChanged = Signal()

    @QEnum
    class GroupMode(IntEnum):
        GroupDisabled = 0
        GroupApplications = 1

    @QEnum
    class SortMode(IntEnum):
        SortDisabled = 0
        SortManual = 1
        SortAlpha = 2
        SortVirtualDesktop = 3
        SortActivity = 4
        SortLastActivated = 5
        SortWindowPositionHorizontal = 6

    ROWS = []  # set by the scene before creation

    def __init__(self, parent=None):
        super().__init__(parent)
        self._rows = [dict(r) for r in TasksModel.ROWS]
        self._settings = {}
        INSTANCES.append(self)

    # QAbstractListModel
    def rowCount(self, parent=ROOT):
        return 0 if parent.isValid() else len(self._rows)

    def data(self, index, role=Qt.ItemDataRole.DisplayRole):
        if not index.isValid() or index.row() >= len(self._rows):
            return None
        row = self._rows[index.row()]
        if role == Qt.ItemDataRole.DisplayRole:
            return row.get("display", "")
        for name, value in ROLES.items():
            if value == role:
                return row.get(name)
        return None

    # Test helpers
    def set_rows(self, rows):
        self.beginResetModel()
        self._rows = [dict(r) for r in rows]
        self.endResetModel()
        self.countChanged.emit()
        self.activeTaskChanged.emit()

    def update(self, row, **values):
        self._rows[row].update(values)
        i = self.index(row, 0)
        self.dataChanged.emit(i, i)
        if "IsActive" in values:
            self.activeTaskChanged.emit()

    def remove(self, row):
        was_active = self._rows[row].get("IsActive")
        self.beginRemoveRows(ROOT, row, row)
        del self._rows[row]
        self.endRemoveRows()
        self.countChanged.emit()
        if was_active:
            self.activeTaskChanged.emit()

    @Property(int, notify=countChanged)
    def count(self):
        return len(self._rows)

    @Property(QModelIndex, notify=activeTaskChanged)
    def activeTask(self):
        for i, r in enumerate(self._rows):
            if r.get("IsActive"):
                return self.index(i, 0)
        return QModelIndex()

    def _setting(name, kind, notify):
        def get(self):
            return self._settings.get(name, kind() if callable(kind) else None)

        def put(self, v):
            self._settings[name] = v
            self.settingsChanged.emit()
        return Property(kind, get, put, notify=notify)

    groupMode = _setting("groupMode", int, settingsChanged)
    sortMode = _setting("sortMode", int, settingsChanged)
    filterByVirtualDesktop = _setting("filterByVirtualDesktop", bool, settingsChanged)
    filterByScreen = _setting("filterByScreen", bool, settingsChanged)
    filterByActivity = _setting("filterByActivity", bool, settingsChanged)
    screenGeometry = _setting("screenGeometry", QRect, settingsChanged)
    filterMinimized = _setting("filterMinimized", bool, settingsChanged)
    virtualDesktop = _setting("virtualDesktop", "QVariant", settingsChanged)


INSTANCES = []


class VirtualDesktopInfo(QObject):
    changed = Signal()
    STATE = {"ids": [], "names": [], "current": None}

    def __init__(self, parent=None):
        super().__init__(parent)
        INSTANCES.append(self)

    def refresh(self):
        self.changed.emit()

    @Property("QVariant", notify=changed)
    def currentDesktop(self):
        return VirtualDesktopInfo.STATE["current"]

    @Property(int, notify=changed)
    def numberOfDesktops(self):
        return len(VirtualDesktopInfo.STATE["ids"])

    @Property("QVariantList", notify=changed)
    def desktopIds(self):
        return list(VirtualDesktopInfo.STATE["ids"])

    @Property("QStringList", notify=changed)
    def desktopNames(self):
        return list(VirtualDesktopInfo.STATE["names"])


# ── org.kde.plasma.workspace.calendar ────────────────────────────────────
HOLIDAYS = "Holidays"   # EventDataDecorator.eventType for holidays (English)
EVENTS = {}             # "yyyy-mm-dd" → [event dicts], set by the scene


class DaysModel(QObject):
    """Just the parts the clock uses: eventsForDate and the change signals.
    Caches the last day asked for, as the real model does."""
    dataChanged = Signal()
    modelReset = Signal()
    agendaUpdated = Signal(QDate)

    def __init__(self, parent=None):
        super().__init__(parent)
        self.manager = None
        self.events = {}
        self._last = None
        self._cached = []
        self.lookups = 0

    @Slot(QObject)
    def setPluginsManager(self, manager):
        self.manager = manager

    @Slot(QDate, result="QVariantList")
    def eventsForDate(self, date):
        if date == self._last:
            return self._cached
        self._last = date
        self.lookups += 1
        self._cached = [dict(e) for e in self.events.get(date.toString("yyyy-MM-dd"), [])]
        return self._cached

    def deliver(self, events):
        """Add-on data arriving; like the real model, the cached day is only
        refreshed when today's events change."""
        self.events = events
        self.dataChanged.emit()
        self.agendaUpdated.emit(QDate.currentDate())


class Calendar(QObject):
    changed = Signal()

    def __init__(self, parent=None):
        super().__init__(parent)
        self._model = DaysModel(self)
        self._model.events = dict(EVENTS)
        self._shown = QDate()
        self._vals = {"days": 0, "weeks": 0, "firstDayOfWeek": 0, "today": None}
        self.moves = []
        CALENDARS.append(self)

    def _val(name, kind, notify):
        def get(self):
            return self._vals[name]

        def put(self, v):
            self._vals[name] = v
            # Like the real one: the first `today` also sets the month shown.
            if name == "today" and not self._shown.isValid() and hasattr(v, "date"):
                d = v.date()
                self._shown = QDate(d.year(), d.month(), 1)
            self.changed.emit()
        return Property(kind, get, put, notify=notify)

    days = _val("days", int, changed)
    weeks = _val("weeks", int, changed)
    firstDayOfWeek = _val("firstDayOfWeek", int, changed)
    today = _val("today", "QVariant", changed)

    @Property(QObject, constant=True)
    def daysModel(self):
        return self._model

    @Property(int, notify=changed)
    def year(self):
        return self._shown.year() if self._shown.isValid() else 0

    @Property(int, notify=changed)
    def month(self):
        return self._shown.month() if self._shown.isValid() else 0

    @Slot(int, int)
    def goToYearAndMonth(self, year, month):
        self._shown = QDate(year, month, 1)
        self.moves.append((year, month))
        self.changed.emit()


CALENDARS = []


# ── org.kde.plasma.workspace.dbus ────────────────────────────────────────
class SessionBus(QObject):
    def __init__(self, parent=None):
        super().__init__(parent)
        self.calls = []

    @Slot("QVariantMap")
    def asyncCall(self, message):
        self.calls.append(dict(message))


SESSION_BUS = SessionBus()


# ── org.kde.kwin (window switcher) ───────────────────────────────────────
class ClientModel(QAbstractListModel):
    """KWin's TabBox ClientModel: rows are dicts with its role names;
    activate() and close() are recorded in .calls."""
    NAMES = ["caption", "desktopName", "minimized", "windowId", "closeable", "icon"]
    ROLES = {int(Qt.ItemDataRole.UserRole) + 1 + i: n for i, n in enumerate(NAMES)}

    def __init__(self, rows, parent=None):
        super().__init__(parent)
        self._rows = [dict(r) for r in rows]
        self.calls = []

    def rowCount(self, parent=ROOT):
        return 0 if parent.isValid() else len(self._rows)

    def roleNames(self):
        return {k: v.encode() for k, v in self.ROLES.items()}

    def data(self, index, role=Qt.ItemDataRole.DisplayRole):
        if not index.isValid() or index.row() >= len(self._rows):
            return None
        row = self._rows[index.row()]
        if role == Qt.ItemDataRole.DisplayRole:
            return row.get("caption", "")
        name = self.ROLES.get(role)
        return row.get(name, False if name in ("minimized", "closeable") else "") if name else None

    def set_rows(self, rows):
        self.beginResetModel()
        self._rows = [dict(r) for r in rows]
        self.endResetModel()

    @Slot(int)
    def activate(self, index):
        self.calls.append(("activate", index))

    @Slot(int)
    def close(self, index):
        self.calls.append(("close", index))


# ── KLocalizedContext (i18n functions) ───────────────────────────────────
def _fill(text, args):
    for i, a in enumerate(args, 1):
        text = text.replace(f"%{i}", str(a))
    return text


class Localized(QObject):
    """English pass-through, like an untranslated Plasma session."""
    @Slot(str, result=str)
    @Slot(str, "QVariant", result=str)
    @Slot(str, "QVariant", "QVariant", result=str)
    def i18n(self, text, *args):
        return _fill(text, args)

    @Slot(str, str, result=str)
    @Slot(str, str, "QVariant", result=str)
    @Slot(str, str, "QVariant", "QVariant", result=str)
    def i18nc(self, context, text, *args):
        return _fill(text, args)

    @Slot(str, str, result=str)
    def i18nd(self, domain, text):
        return text

    @Slot(str, str, str, result=str)
    def i18ndc(self, domain, context, text):
        return text


LOCALIZED = Localized()


def register(engine_import_dir: Path = HERE / "mocks"):
    """Register every mock module. Call once, before creating engines."""
    qmlRegisterUncreatableType(Plasmoid, "org.kde.plasma.plasmoid", 1, 0, "Plasmoid", "attached")
    qml("org.kde.plasma.plasmoid", "PlasmoidItem")

    qmlRegisterUncreatableType(Theme, "org.kde.kirigami", 2, 0, "Theme", "attached")
    qmlRegisterSingletonType(QUrl.fromLocalFile(str(engine_import_dir / "Units.qml")),
                             "org.kde.kirigami", 2, 0, "Units")
    qmlRegisterType(QUrl.fromLocalFile(str(engine_import_dir / "Icon.qml")), "org.kde.kirigami", 2, 0, "Icon")

    qmlRegisterUncreatableType(AbstractTasksModel, "org.kde.taskmanager", 0, 1, "AbstractTasksModel",
                               "enums")
    qmlRegisterType(TasksModel, "org.kde.taskmanager", 0, 1, "TasksModel")
    qmlRegisterType(VirtualDesktopInfo, "org.kde.taskmanager", 0, 1, "VirtualDesktopInfo")

    qmlRegisterSingletonInstance(SessionBus, "org.kde.plasma.workspace.dbus", 1, 0, "SessionBus",
                                 SESSION_BUS)

    qml("org.kde.plasma.core", "Action")
    qml("org.kde.plasma.extras", "Representation")
    qml("org.kde.plasma.workspace.calendar", "EventPluginsManager")
    qmlRegisterType(Calendar, "org.kde.plasma.workspace.calendar", 1, 0, "Calendar")
    qml("org.kde.plasma.clock", "Clock")
    qml("org.kde.ksysguard.sensors", "Sensor")
    qml("org.kde.kwin", "WindowThumbnail")
    qmlRegisterSingletonType(QUrl.fromLocalFile(str(engine_import_dir / "KCMLauncher.qml")),
                             "org.kde.kcmutils", 1, 0, "KCMLauncher")


def qml(uri, name):
    qmlRegisterType(QUrl.fromLocalFile(str(HERE / "mocks" / f"{name}.qml")), uri, 1, 0, name)
