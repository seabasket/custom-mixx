import QtQuick

Rectangle {
    id: root

    required property real unit
    required property string text
    property bool highlighted: false

    signal clicked

    color: !enabled ? "#17171b" : highlighted ? "#f2f2f2" : "#2a2a30"
    height: 60 * unit
    radius: 4 * unit

    Label {
        anchors.centerIn: parent
        color: !root.enabled ? "#6a6a70" : root.highlighted ? "#0b0b0d" : "#f2f2f2"
        font.pixelSize: 20 * root.unit
        text: root.text
    }
    MouseArea {
        anchors.fill: parent

        onClicked: root.clicked()
    }
}
