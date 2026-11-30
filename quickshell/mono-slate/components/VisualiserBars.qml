import QtQuick
import qs.core
import qs.services

// Dot-matrix spectrum: each bar is a column of square dots, lit from the
// bottom. The tallest lit dot of each column is drawn slightly brighter.
// Painted on a Canvas so a 30 fps stream costs one repaint per frame.
Canvas {
    id: root

    property var values: Visualiser.values
    property int rows: 8
    property real dot: 3
    property color ink: Theme.color.text
    property color dim: Theme.color.border

    implicitHeight: rows * (dot + 2)
    renderStrategy: Canvas.Cooperative

    onValuesChanged: if (visible) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onWidthChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const n = values.length;
        if (n === 0) return;
        const colW = width / n;
        const pitch = height / rows;
        const d = Math.min(dot, colW - 1, pitch - 1);
        for (let i = 0; i < n; i++) {
            const lit = Math.round(Math.max(0, Math.min(1, values[i])) * rows);
            const x = Math.round(i * colW + (colW - d) / 2);
            for (let r = 0; r < rows; r++) {
                const on = r < lit;
                ctx.fillStyle = on ? (r === lit - 1 ? Theme.color.text : root.ink) : root.dim;
                ctx.globalAlpha = on ? (r === lit - 1 ? 1 : 0.75) : 0.6;
                ctx.fillRect(x, Math.round(height - (r + 1) * pitch + (pitch - d) / 2), d, d);
            }
        }
        ctx.globalAlpha = 1;
    }
}
