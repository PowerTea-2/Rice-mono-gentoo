import QtQml
QtObject {
    enum Enum { None, Hours, Minutes, Seconds }
    property int precision: 3
    property date date: new Date(2026, 10, 30, 21, 47)
}
