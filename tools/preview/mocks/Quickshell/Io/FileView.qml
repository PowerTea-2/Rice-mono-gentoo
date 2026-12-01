import QtQml
// Mock: reads real files synchronously via XHR (needs QML_XHR_ALLOW_FILE_READ=1).
// Note: the real FileView also has a `loaded` bool property; here it is only a signal.
QtObject {
    default property QtObject adapter
    property string path
    property bool watchChanges
    property bool blockWrites
    function setText(t) {}
    property bool printErrors
    property string _text: ""
    property bool preload: true
    signal saved()
    signal loaded()
    signal fileChanged()
    signal adapterUpdated()
    signal loadFailed(int error)
    function text() { return _text; }
    function writeAdapter() {}
    function reload() {
        if (!path || path.endsWith(".json")) { loadFailed(2); return; }
        const x = new XMLHttpRequest();
        x.open("GET", "file://" + path, false);
        try { x.send(); } catch (e) { loadFailed(2); return; }
        // A missing file reads as empty here; the real FileView reports it as a
        // failure (FileNotFound), so mirror that.
        if (x.responseText === "") { loadFailed(2); return; }
        _text = x.responseText;
        loaded();
    }
    onPathChanged: Qt.callLater(reload)
}
