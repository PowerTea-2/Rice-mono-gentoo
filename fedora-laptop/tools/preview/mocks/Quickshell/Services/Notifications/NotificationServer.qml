import QtQml
QtObject {
    property bool keepOnReload; property bool persistenceSupported; property bool bodySupported
    property bool bodyMarkupSupported; property bool bodyHyperlinksSupported; property bool bodyImagesSupported
    property bool actionsSupported; property bool imageSupported
    signal notification(var n)
}
