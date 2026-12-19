import QtQml
// Mock: instantiates its default component when active.
QtObject {
    id: l
    default property Component component
    property bool active: false
    property QtObject item: null
    onActiveChanged: item = active && component ? component.createObject(l) : null
    Component.onCompleted: if (active && component) item = component.createObject(l)
}
