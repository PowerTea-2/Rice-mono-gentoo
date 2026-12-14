import QtQuick
import QtQuick.Layouts

// PlasmaQuick's PlasmoidItem: shows the preferred representation inline,
// as a panel does. The harness reads repWidth to lay the panel out.
Item {
    id: item

    property Component compactRepresentation
    property Component fullRepresentation
    property Component preferredRepresentation
    property bool expanded: false
    property bool hideOnWindowDeactivate: false
    property string toolTipMainText
    property string toolTipSubText
    property Item compactRepresentationItem
    property Item fullRepresentationItem

    property Item rep: null
    readonly property real repWidth: rep ? Math.max(rep.Layout.minimumWidth, rep.Layout.preferredWidth) : 0

    function createFull(parentItem) {
        fullRepresentationItem = fullRepresentation.createObject(parentItem, { width: parentItem.width, height: parentItem.height });
        return fullRepresentationItem;
    }

    Component.onCompleted: {
        const c = preferredRepresentation ?? fullRepresentation;
        rep = c.createObject(item);
        rep.width = Qt.binding(() => item.width);
        rep.height = Qt.binding(() => item.height);
        if (c === compactRepresentation)
            compactRepresentationItem = rep;
        else
            fullRepresentationItem = rep;
    }
}
