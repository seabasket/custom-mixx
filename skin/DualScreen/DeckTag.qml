import QtQuick
import "DeckColors.js" as DeckColors

// Tells which deck a strip belongs to, at its left end.
Rectangle {
    id: root

    required property string group
    required property real unit

    anchors.bottom: parent.bottom
    anchors.left: parent.left
    anchors.top: parent.top
    color: DeckColors.forGroup(group)
    width: 34 * unit

    Label {
        anchors.centerIn: parent
        color: "#0b0b0d"
        font.bold: true
        font.pixelSize: 20 * root.unit
        text: DeckColors.number(root.group)
    }
}
