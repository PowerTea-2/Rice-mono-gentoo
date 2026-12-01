import QtQuick
import qs.core

// Staggered entrance for the children of an existing Column / Row / Grid.
// Each visible child fades in and rises `rise` px into place, starting
// `Motion.stagger` ms after the previous one. One NumberAnimation drives the
// whole sequence (no per-child animations), and the layout itself is never
// touched: the offset is a Translate transform added to each child once.
//
//   Stagger { id: s; target: myColumn }
//   ...  s.play()   // e.g. when a panel opens or a section changes
//
// With animations off / reduced motion, play() just shows everything.
QtObject {
    id: root

    property Item target
    property real rise: 10
    property int itemDuration: Motion.d(260)
    property int maxItems: 12            // later children appear with the last step

    property real progress: 1
    property var _items: []

    function _children() {
        if (!target) return [];
        const out = [];
        for (let i = 0; i < target.children.length; i++) {
            const c = target.children[i];
            // Skip Repeaters and other zero-size helpers.
            if (c.visible && c.width > 0 && c.height > 0) out.push(c);
        }
        return out;
    }

    function _translate(item) {
        for (let i = 0; i < item.transform.length; i++)
            if (item.transform[i].objectName === "staggerShift") return item.transform[i];
        const t = Qt.createQmlObject('import QtQuick; Translate { objectName: "staggerShift" }', item);
        const list = [];
        for (let i = 0; i < item.transform.length; i++) list.push(item.transform[i]);
        list.push(t);
        item.transform = list;
        return t;
    }

    function play() {
        _items = _children().map(c => ({ item: c, shift: _translate(c) }));
        if (!Motion.enabled || _items.length === 0) {
            progress = 1;
            _apply();
            return;
        }
        anim.stop();
        progress = 0;
        _apply();
        anim.duration = itemDuration + Math.min(_items.length - 1, maxItems) * Motion.stagger;
        anim.start();
    }

    function _apply() {
        const total = Math.max(1, anim.duration);
        const n = _items.length;
        for (let i = 0; i < n; i++) {
            const start = Math.min(i, maxItems) * Motion.stagger;
            let p = (progress * total - start) / Math.max(1, itemDuration);
            p = Math.max(0, Math.min(1, p));
            const e = 1 - Math.pow(1 - p, 3);          // ease-out cubic
            _items[i].item.opacity = e;
            _items[i].shift.y = (1 - e) * rise;
        }
    }

    onProgressChanged: _apply()

    property NumberAnimation anim: NumberAnimation {
        target: root
        property: "progress"
        from: 0
        to: 1
        easing.type: Easing.Linear
    }
}
