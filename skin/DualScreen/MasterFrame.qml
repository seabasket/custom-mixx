import QtQuick

// The orange frame around the deck that is the master.
Rectangle {
    id: root

    required property real unit

    anchors.fill: parent
    border.color: "#ff7a00"
    border.width: Math.round(5 * unit)
    color: "transparent"

    // Keeps the frame apart from the orange of deck 2.
    Rectangle {
        anchors.fill: parent
        anchors.margins: root.border.width
        border.color: "#0b0b0d"
        border.width: Math.round(2 * root.unit)
        color: "transparent"
    }
}
