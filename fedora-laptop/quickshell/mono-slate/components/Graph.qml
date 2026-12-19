import QtQuick
import qs.core

// Sparkline / area graph for a history array (oldest first).
// Repaints only when the data changes and the item is visible.
Canvas {
    id: root

    property var values: []
    // Fixed scale (e.g. 1 for 0..1 usage). 0 = auto-scale to the data's max.
    property real maximum: 1
    // Number of slots across the width; fewer values are right-aligned so
    // the graph fills in from the right as history accumulates.
    property int capacity: 60
    property color lineColor: Theme.color.text
    property real fillOpacity: 0.12
    property bool dotted: false        // dot-matrix columns instead of a line

    readonly property real scaleMax: maximum > 0 ? maximum
        : Math.max(1e-9, ...(values.length ? values : [0])) * 1.15

    implicitHeight: 36
    renderStrategy: Canvas.Cooperative

    onValuesChanged: if (visible) requestPaint()
    onVisibleChanged: if (visible) requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onLineColorChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const n = values.length;
        if (n === 0 || width <= 0 || height <= 0) return;

        const slots = Math.max(capacity, n);
        const step = width / Math.max(1, slots - 1);
        const x0 = width - (n - 1) * step;
        const y = v => height - 1 - Math.max(0, Math.min(1, v / scaleMax)) * (height - 2);

        if (dotted) {
            // Nothing-style dot matrix: one column of dots per sample.
            const pitch = 3;
            ctx.fillStyle = lineColor;
            for (let i = 0; i < n; i += 1) {
                const x = Math.round(x0 + i * step);
                const top = y(values[i]);
                for (let yy = height - 2; yy >= top; yy -= pitch)
                    ctx.fillRect(x, yy, 1.5, 1.5);
            }
            return;
        }

        ctx.beginPath();
        ctx.moveTo(x0, y(values[0]));
        for (let i = 1; i < n; i++) ctx.lineTo(x0 + i * step, y(values[i]));

        ctx.lineWidth = 1.25;
        ctx.strokeStyle = lineColor;
        ctx.lineJoin = "round";
        ctx.stroke();

        if (fillOpacity > 0) {
            ctx.lineTo(x0 + (n - 1) * step, height);
            ctx.lineTo(x0, height);
            ctx.closePath();
            ctx.fillStyle = Qt.rgba(lineColor.r, lineColor.g, lineColor.b, fillOpacity);
            ctx.fill();
        }
    }
}
