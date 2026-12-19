pragma Singleton
import QtQml
QtObject {
    enum Enum { Success, Unknown, FileNotFound }
    function toString(e) { return "error " + e; }
}
