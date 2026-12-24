import Mixxx 1.0 as Mixxx
import QtQuick

// Everything on one physical screen: the selected deck, a strip for the deck
// hidden behind it, and the library when browsing.
Rectangle {
    id: root

    required property var groups
    // The other screen's deck to beat match with
    required property string otherGroup
    required property string layerKey
    required property string browseKey
    required property string otherBrowseKey
    required property var beats
    required property var updater
    required property var sticks
    property bool settingUp: false
    // The left screen is player 1 and has the first USB stick, the right one player 2.
    readonly property int ownPlayer: groups[0] === "[Channel1]" ? 1 : 2
    // Whose stick Browse opens, set with the 1 or 2 switch.
    property int browsePlayer: ownPlayer

    readonly property int deckLayer: !twoDecks && layerControl.value > 0 ? 1 : 0
    // The master of this screen's decks, or the visible one while both are stopped.
    property string masterGroup: groups[0]
    readonly property bool twoDecks: twoDecksControl.value > 0
    readonly property bool browsing: browseControl.value > 0
    // Sizes are written for a 600 px high screen.
    readonly property real unit: height / 600

    function openBrowser() {
        browser.openPlayerIfOther(browsePlayer);
        browseControl.value = 1;
    }
    function chooseMaster() {
        masterGroup = beats.masterOf(groups)?.group ?? groups[deckLayer];
    }

    color: "#0b0b0d"

    Component.onCompleted: chooseMaster()
    onDeckLayerChanged: chooseMaster()

    Connections {
        function onDeckChanged() {
            root.chooseMaster();
        }

        target: root.beats
    }
    Mixxx.ControlProxy {
        id: layerControl

        group: "[Skin]"
        key: root.layerKey
    }
    Mixxx.ControlProxy {
        id: browseControl

        group: "[Skin]"
        key: root.browseKey

        // The embedded library can only exist once, so it moves between screens.
        onValueChanged: {
            if (value > 0) {
                root.settingUp = false;
                otherBrowseControl.value = 0;
                // Also when a controller opened it
                browser.openPlayerIfOther(root.browsePlayer);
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
            anchors.right: column.left
            anchors.top: parent.top
            browsing: root.browsing || root.settingUp
            group: modelData
            beats: root.beats
            otherGroup: root.otherGroup
            unit: root.unit
            visible: index === root.deckLayer

            onTrackLoaded: {
                browseControl.value = 0;
                otherBrowseControl.value = 0;
            }
        }
    }
    // Kept while closed, so that it opens where it was.
    PlayerBrowser {
        id: browser

        anchors.bottom: strip.top
        anchors.left: parent.left
        anchors.right: column.left
        anchors.top: parent.top
        anchors.topMargin: 84 * root.unit
        group: root.groups[root.deckLayer]
        sticks: root.sticks
        unit: root.unit
        visible: root.browsing

        onCloseRequested: browseControl.value = 0
    }
    BrowseColumn {
        id: column

        anchors.bottom: strip.top
        anchors.right: parent.right
        anchors.top: parent.top
        browsing: root.browsing
        player: root.browsePlayer
        sticks: root.sticks
        unit: root.unit
        width: 104 * root.unit

        onBackPressed: browser.back()
        // Flipping the switch opens that player's stick at once.
        onPlayerPicked: number => {
            root.browsePlayer = number;
            browser.openPlayer(number);
            browseControl.value = 1;
        }
        onPushed: root.browsing ? browser.push() : root.openBrowser()
        onTurned: steps => root.browsing ? browser.turn(steps) : root.openBrowser()
    }
    Loader {
        active: root.settingUp
        anchors.bottom: strip.top
        anchors.left: parent.left
        anchors.right: column.left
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
        isMaster: root.beats.master.group === group && root.beats.master.loaded
        settingUp: root.settingUp
        showDeck: !root.twoDecks
        unit: root.unit
        updateAvailable: root.updater.state === "available"

        onBrowseClicked: {
            if (root.browsing) {
                browseControl.value = 0;
            } else {
                root.openBrowser();
            }
        }
        onSetupClicked: {
            browseControl.value = 0;
            root.settingUp = !root.settingUp;
        }
        onDeckClicked: layerControl.value = 1 - root.deckLayer
    }
}
