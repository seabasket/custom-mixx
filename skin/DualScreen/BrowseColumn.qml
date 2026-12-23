import QtQuick
import "DeckColors.js" as DeckColors

// Stands in for the browse knob, BACK and the USB select of a CDJ until the
// unit has real ones: the 1 or 2 switch picks whose USB stick Browse opens,
// dragging the knob around turns it, and a click pushes it.
Rectangle {
    id: root

    required property real unit
    required property var sticks
    // The player whose stick Browse opens: 1 or 2
    required property int player
    required property bool browsing

    signal backPressed
    signal playerPicked(int player)
    signal pushed
    signal turned(int steps)

    color: "#121216"

    Column {
        id: switchArea

        anchors.left: parent.left
        anchors.margins: 8 * root.unit
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 4 * root.unit

        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            color: "#8a8a90"
            font.pixelSize: 14 * root.unit
            text: "USB"
        }
        Row {
            id: segments

            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4 * root.unit

            Repeater {
                model: [1, 2]

                Rectangle {
                    id: segment

                    required property int modelData
                    readonly property bool chosen: root.player === modelData
                    readonly property color playerColor: DeckColors.forGroup("[Channel" + modelData + "]")

                    border.color: playerColor
                    border.width: 2
                    color: chosen ? playerColor : "transparent"
                    height: 44 * root.unit
                    radius: 4 * root.unit
                    width: (switchArea.width - segments.spacing) / 2

                    Label {
                        anchors.centerIn: parent
                        color: segment.chosen ? "#0b0b0d" : segment.playerColor
                        font.bold: true
                        font.pixelSize: 22 * root.unit
                        text: segment.modelData
                    }
                    MouseArea {
                        anchors.fill: parent

                        onClicked: root.playerPicked(segment.modelData)
                    }
                }
            }
        }
        Label {
            color: root.sticks.rootOf(root.player) ? "#f2f2f2" : "#6a6a70"
            font.pixelSize: 13 * root.unit
            horizontalAlignment: Text.AlignHCenter
            text: root.sticks.nameOf(root.player) || "No stick"
            width: parent.width
        }
    }

    // The knob
    Item {
        id: knob

        // Detents per turn, as on a CDJ's rotary selector
        readonly property int steps: 20
        property real angle: 0

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        height: width
        width: parent.width - 12 * root.unit

        Rectangle {
            anchors.fill: parent
            border.color: knobArea.pressed ? "#f2f2f2" : "#3a3a42"
            border.width: 2 * root.unit
            color: knobArea.pressed && !knobArea.turning ? "#2f2f36" : "#202026"
            radius: width / 2
            rotation: knob.angle

            // The notch that shows how far it turned
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: 6 * root.unit
                color: root.browsing ? "#f2f2f2" : "#8a8a90"
                height: parent.height * 0.22
                radius: width / 2
                width: 5 * root.unit
            }
        }
        Label {
            anchors.centerIn: parent
            color: "#8a8a90"
            font.pixelSize: 12 * root.unit
            text: "PUSH"
        }
        MouseArea {
            id: knobArea

            property real lastAngle: 0
            // How far it turned since the last detent, in degrees
            property real travel: 0
            property bool turning: false

            function angleAt(x, y) {
                return Math.atan2(y - height / 2, x - width / 2) * 180 / Math.PI;
            }

            anchors.fill: parent
            preventStealing: true

            onPositionChanged: mouse => {
                const angle = angleAt(mouse.x, mouse.y);
                // The shortest way round, clockwise is down the list.
                const change = ((angle - lastAngle + 540) % 360) - 180;
                lastAngle = angle;
                knob.angle += change;
                travel += change;
                const detent = 360 / knob.steps;
                while (Math.abs(travel) >= detent) {
                    const step = travel > 0 ? 1 : -1;
                    travel -= step * detent;
                    turning = true;
                    root.turned(step);
                }
            }
            onPressed: mouse => {
                lastAngle = angleAt(mouse.x, mouse.y);
                travel = 0;
                turning = false;
            }
            onReleased: {
                if (!turning) {
                    root.pushed();
                }
            }
            onWheel: wheel => {
                const steps = Math.round(-wheel.angleDelta.y / 120);
                if (steps !== 0) {
                    knob.angle += steps * 360 / knob.steps;
                    root.turned(steps);
                }
            }
        }
    }

    PanelButton {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8 * root.unit
        anchors.left: parent.left
        anchors.leftMargin: 8 * root.unit
        anchors.right: parent.right
        anchors.rightMargin: 8 * root.unit
        enabled: root.browsing
        height: 52 * root.unit
        text: "Back"
        unit: root.unit

        onClicked: root.backPressed()
    }
}
