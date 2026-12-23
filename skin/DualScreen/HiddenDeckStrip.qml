import Mixxx 1.0 as Mixxx
import QtQuick
import "DeckColors.js" as DeckColors

// Keeps the deck that is not shown visible: it may still be playing.
Rectangle {
    id: root

    required property string group
    required property real unit
    required property bool browsing
    required property bool isMaster
    required property bool settingUp
    required property bool showDeck
    required property bool updateAvailable
    readonly property var player: Mixxx.PlayerManager.getPlayer(group)
    readonly property color deckColor: DeckColors.forGroup(group)
    readonly property bool playing: playControl.value > 0

    signal browseClicked
    signal deckClicked
    signal setupClicked

    color: "#17171b"

    Mixxx.ControlProxy { id: playControl; group: root.group; key: "play_indicator" }
    Mixxx.ControlProxy { id: durationControl; group: root.group; key: "duration" }
    Mixxx.ControlProxy { id: positionControl; group: root.group; key: "playposition" }
    Mixxx.ControlProxy { id: bpmControl; group: root.group; key: "bpm" }

    Item {
        id: deckArea

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: setupButton.left
        anchors.top: parent.top
        visible: root.showDeck

        Rectangle {
            id: badge

            anchors.left: parent.left
            anchors.leftMargin: 12 * root.unit
            anchors.verticalCenter: parent.verticalCenter
            border.color: root.deckColor
            border.width: 2
            color: root.playing ? root.deckColor : "transparent"
            height: 36 * root.unit
            radius: 4 * root.unit
            width: height

            Label {
                anchors.centerIn: parent
                color: root.playing ? "#0b0b0d" : root.deckColor
                font.bold: true
                font.pixelSize: 22 * root.unit
                text: DeckColors.number(root.group)
            }
        }
        Label {
            anchors.left: badge.right
            anchors.leftMargin: 12 * root.unit
            anchors.right: numbers.left
            anchors.rightMargin: 12 * root.unit
            anchors.verticalCenter: parent.verticalCenter
            color: root.player?.isLoaded ? "#f2f2f2" : "#8a8a90"
            font.pixelSize: 20 * root.unit
            text: root.player?.isLoaded ? (root.playing ? "Playing: " : "Paused: ") + (root.player.currentTrack?.title ?? "") : "Empty"
        }
        Label {
            id: numbers

            anchors.right: parent.right
            anchors.rightMargin: 16 * root.unit
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: 20 * root.unit
            text: bpmControl.value.toFixed(1) + "   -" + DeckColors.time(durationControl.value * (1 - positionControl.value))
            visible: root.player?.isLoaded ?? false
        }
        MasterFrame {
            unit: root.unit
            visible: root.isMaster
        }
        MouseArea {
            anchors.fill: parent

            onClicked: root.deckClicked()
        }
    }
    PanelButton {
        id: setupButton

        anchors.right: browseButton.left
        anchors.rightMargin: 2
        height: parent.height
        highlighted: root.settingUp || root.updateAvailable
        radius: 0
        text: root.settingUp ? "Close" : root.updateAvailable ? "Update" : "Setup"
        unit: root.unit
        width: 110 * root.unit

        onClicked: root.setupClicked()
    }
    PanelButton {
        id: browseButton

        anchors.right: parent.right
        height: parent.height
        highlighted: root.browsing
        radius: 0
        text: root.browsing ? "Close" : "Browse"
        unit: root.unit
        width: 150 * root.unit

        onClicked: root.browseClicked()
    }
}
