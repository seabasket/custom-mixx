import QtQuick

// The master's beats, on the same time scale as the waveform below: where a
// line meets a beat of the waveform, the two will play together.
Rectangle {
    id: root

    required property var master
    required property real unit
    required property real zoom

    color: "#101014"

    BeatLines {
        id: lines

        anchors.fill: parent
        beatHeight: height * 0.55
        deck: root.master
        unit: root.unit
        zoom: root.zoom
    }
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.top: parent.top
        color: "#f2f2f2"
        width: Math.max(1, Math.round(root.unit))
        x: lines.playMarkerX
    }
    DeckTag {
        group: root.master.group
        unit: root.unit
        visible: root.master.loaded
    }
    // Touch a beat to make it the first of the bar.
    MouseArea {
        anchors.fill: parent

        onClicked: mouse => root.master.startBarNear(lines.secondsAt(mouse.x))
    }
}
