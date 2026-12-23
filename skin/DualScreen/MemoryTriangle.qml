import QtQuick

// The red triangle that marks a memory cue, pointing down.
Canvas {
    id: root

    property color color: "#ff2d2d"
    required property real size

    height: size * 0.7
    width: size

    onColorChanged: requestPaint()
    onHeightChanged: requestPaint()
    onWidthChanged: requestPaint()
    onPaint: {
        const context = getContext("2d");
        context.reset();
        context.fillStyle = root.color;
        context.beginPath();
        context.moveTo(0, 0);
        context.lineTo(width, 0);
        context.lineTo(width / 2, height);
        context.closePath();
        context.fill();
    }
}
