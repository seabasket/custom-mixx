import Mixxx 1.0 as Mixxx
import QtQuick

// Everything on one physical screen: the selected deck, a strip for the deck
// hidden behind it, and the library when browsing.
Rectangle {
    id: root

    required property var groups
    // The deck that the other screen shows
    required property string otherGroup
    required property string layerKey
    required property string browseKey
    required property string otherBrowseKey
    required property var masterBeats
    required property UsbBrowser usbBrowser
    required property var updater
    property bool settingUp: false

    readonly property int deckLayer: !twoDecks && layerControl.value > 0 ? 1 : 0
    readonly property string group: groups[deckLayer]
    readonly property bool twoDecks: twoDecksControl.value > 0
    readonly property bool browsing: browseControl.value > 0
    // Sizes are written for a 600 px high screen.
    readonly property real unit: height / 600

    color: "#0b0b0d"

    Mixxx.ControlProxy {
        id: layerControl

        group: "[Skin]"
        key: root.layerKey
    }
    Mixxx.ControlProxy {
        id: browseControl

        group: "[Skin]"
        key: root.browseKey

        // There is one place in the library, so it moves between screens.
        onValueChanged: {
            if (value > 0) {
                root.settingUp = false;
                otherBrowseControl.value = 0;
            }
        }
    }
    Mixxx.ControlProxy {
        id: twoDecksControl

        group: "[Skin]"
        key: "dual_two_decks"
    }
    Mixxx.ControlProxy {
        id: otherBrowseControl

        group: "[Skin]"
        key: root.otherBrowseKey
    }

    // Both decks stay loaded, so switching is instant. Qt does not draw
    // the hidden one.
    Repeater {
        model: root.groups

        DeckView {
            required property int index
            required property string modelData

            anchors.bottom: strip.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            browsing: root.browsing || root.settingUp
            group: modelData
            masterBeats: root.masterBeats
            otherGroup: root.otherGroup
            unit: root.unit
            visible: index === root.deckLayer

            onTrackLoaded: {
                browseControl.value = 0;
                otherBrowseControl.value = 0;
            }
        }
    }
    Loader {
        active: root.browsing
        anchors.bottom: strip.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 84 * root.unit

        sourceComponent: UsbLibraryPanel {
            browser: root.usbBrowser
            group: root.group
            unit: root.unit
        }
    }
    Loader {
        active: root.settingUp
        anchors.bottom: strip.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 84 * root.unit

        sourceComponent: SetupPanel {
            unit: root.unit
            updater: root.updater
        }
    }
    HiddenDeckStrip {
        id: strip

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        browsing: root.browsing
        group: root.groups[1 - root.deckLayer]
        height: 60 * root.unit
        settingUp: root.settingUp
        showDeck: !root.twoDecks
        unit: root.unit
        updateAvailable: root.updater.state === "available"

        onBrowseClicked: browseControl.value = root.browsing ? 0 : 1
        onSetupClicked: {
            browseControl.value = 0;
            root.settingUp = !root.settingUp;
        }
        onDeckClicked: layerControl.value = 1 - root.deckLayer
    }
}
