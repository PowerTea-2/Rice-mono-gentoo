pragma Singleton
import QtQml
QtObject { property var items: { const a = []; a.values = a; return a; } }
