import Mixxx 1.0 as Mixxx
import QtQuick

// Updates, preferences and screen placement.
Rectangle {
    id: root

    required property real unit
    required property var updater
    readonly property bool playing: play1.value + play2.value + play3.value + play4.value > 0
    readonly property string updateText: {
        switch (updater.state) {
        case "checking":
            return "Version " + updater.current + ". Looking for a newer one.";
        case "current":
            return "Version " + updater.current + ". This is the newest.";
        case "available":
            return "Version " + updater.latest + " is ready. You have " + updater.current + ".";
        default:
            return "Version " + updater.current + ". Could not check for a newer one.";
        }
    }

    color: "#0b0b0d"

    Mixxx.ControlProxy { id: play1; group: "[Channel1]"; key: "play" }
    Mixxx.ControlProxy { id: play2; group: "[Channel2]"; key: "play" }
    Mixxx.ControlProxy { id: play3; group: "[Channel3]"; key: "play" }
    Mixxx.ControlProxy { id: play4; group: "[Channel4]"; key: "play" }
    Mixxx.ControlProxy { id: swapControl; group: "[Skin]"; key: "dual_swap_screens" }

    Column {
        anchors.left: parent.left
        anchors.margins: 24 * root.unit
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 14 * root.unit

        Label {
            font.pixelSize: 22 * root.unit
            text: root.playing ? "Stop all decks to update." : root.updateText
            width: parent.width
        }
        PanelButton {
            enabled: !root.playing && root.updater.state !== "checking"
            highlighted: root.updater.state === "available"
            text: root.updater.state === "available" ? "Update and restart" : root.updater.state === "unknown" ? "Try the update anyway" : "Check again"
            unit: root.unit
            width: parent.width

            onClicked: {
                if (root.updater.state === "current") {
                    root.updater.check();
                } else {
                    root.updater.update();
                }
            }
        }
        PanelButton {
            text: "Sound and controller settings"
            unit: root.unit
            width: parent.width

            onClicked: Mixxx.PreferencesDialog.show()
        }
        PanelButton {
            text: Mixxx.Config.configStartInFullscreenKey ? "Show as windows" : "Fill both screens"
            unit: root.unit
            width: parent.width

            onClicked: Mixxx.Config.configStartInFullscreenKey = !Mixxx.Config.configStartInFullscreenKey
        }
        PanelButton {
            text: "Swap left and right screens"
            unit: root.unit
            width: parent.width

            onClicked: swapControl.value = swapControl.value > 0 ? 0 : 1
        }
    }
}
