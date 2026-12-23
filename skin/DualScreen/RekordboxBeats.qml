import Mixxx 1.0 as Mixxx
import QtQml
import QtQuick
import "GridMatch.js" as GridMatch

// Gives a track from a rekordbox stick rekordbox's beat grid and key, however
// it was loaded, so the stick plays as it would on a CDJ. Mixxx analyses each
// new track itself, and a skin cannot set a grid, so this adjusts Mixxx's grid
// with the controls for that until the two match. Tracks without rekordbox's
// analysis keep Mixxx's, and say so.
QtObject {
    id: root

    required property var deck
    // rekordbox: the grid is rekordbox's. working: not yet. mixxx: there is no
    // rekordbox analysis. variable: rekordbox's tempo changes, which Mixxx's
    // controls cannot follow. none: no track.
    property string state: "none"
    readonly property bool usesMixxxAnalysis: deck.loaded && (state === "mixxx" || state === "variable")
    readonly property string warning: state === "variable" ? "RB grid changes tempo, Mixxx analyzed" : "RB analysis not found, Mixxx analyzed"
    // The track this is for, and how many changes it made to its grid
    property string url: ""
    property int changes: 0
    // rekordbox's key as Mixxx writes it, and how often it was set
    property string keyText: ""
    property int keySets: 0
    // Mixxx's beats when this last changed the grid: wait for new ones before
    // looking again, or every check would change it once more.
    property var beatsBefore: null

    function check() {
        if (!deck.loaded || !deck.trackUrl) {
            state = "none";
            return;
        }
        if (deck.trackUrl !== url) {
            url = deck.trackUrl;
            changes = 0;
            keyText = "";
            keySets = 0;
            beatsBefore = null;
            state = "working";
        }
        // Wait for the stick to be read.
        if (!deck.hasRekordbox) {
            return;
        }
        if (!deck.hasRekordboxGrid) {
            state = "mixxx";
            return;
        }
        const key = deck.rekordbox.key;
        // Mixxx's key analysis finishes after its beats and replaces the key,
        // so set it again when that happens.
        if (key && deck.track && deck.track.keyText !== (keyText || key) && keySets < 4) {
            keySets++;
            deck.track.keyText = key;
            keyText = deck.track.keyText;
        }
        if (beatsBefore !== null && deck.beats === beatsBefore) {
            return;
        }
        beatsBefore = null;
        const step = GridMatch.plan(deck.beats, deck.rekordbox.times.map(time => time + deck.cueOffset));
        switch (step.action) {
        case "done":
            state = "rekordbox";
            return;
        case "variable":
            state = "variable";
            return;
        case "wait":
            return;
        }
        // Give up rather than fight Mixxx, for example over a locked grid.
        if (changes >= 8) {
            state = "mixxx";
            return;
        }
        changes++;
        beatsBefore = deck.beats;
        stuck.restart();
        const control = controls[step.key];
        if (step.action === "move") {
            control.value = step.steps;
            control.value = 0;
        } else {
            for (let i = 0; i < step.steps; i++) {
                control.value = 1;
                control.value = 0;
            }
        }
        // Mixxx's new beats arrive by onBeatsChanged.
    }

    // Mixxx's controls for adjusting a grid, by their keys
    readonly property var controls: ({
        beats_adjust_faster: adjustFaster,
        beats_adjust_slower: adjustSlower,
        beats_translate_move: translateMove,
        beats_set_double: setDouble,
        beats_set_halve: setHalve,
        beats_set_threehalves: setThreeHalves,
        beats_set_twothirds: setTwoThirds,
        beats_set_threefourths: setThreeFourths,
        beats_set_fourthirds: setFourThirds
    })
    readonly property Mixxx.ControlProxy adjustFaster: Mixxx.ControlProxy { group: root.deck.group; key: "beats_adjust_faster" }
    readonly property Mixxx.ControlProxy adjustSlower: Mixxx.ControlProxy { group: root.deck.group; key: "beats_adjust_slower" }
    readonly property Mixxx.ControlProxy translateMove: Mixxx.ControlProxy { group: root.deck.group; key: "beats_translate_move" }
    readonly property Mixxx.ControlProxy setDouble: Mixxx.ControlProxy { group: root.deck.group; key: "beats_set_double" }
    readonly property Mixxx.ControlProxy setHalve: Mixxx.ControlProxy { group: root.deck.group; key: "beats_set_halve" }
    readonly property Mixxx.ControlProxy setThreeHalves: Mixxx.ControlProxy { group: root.deck.group; key: "beats_set_threehalves" }
    readonly property Mixxx.ControlProxy setTwoThirds: Mixxx.ControlProxy { group: root.deck.group; key: "beats_set_twothirds" }
    readonly property Mixxx.ControlProxy setThreeFourths: Mixxx.ControlProxy { group: root.deck.group; key: "beats_set_threefourths" }
    readonly property Mixxx.ControlProxy setFourThirds: Mixxx.ControlProxy { group: root.deck.group; key: "beats_set_fourthirds" }
    // In case Mixxx did not change the grid, for example because it is locked
    readonly property Timer stuck: Timer {
        interval: 3000

        onTriggered: {
            root.beatsBefore = null;
            root.check();
        }
    }
    readonly property Connections trackConnection: Connections {
        function onKeyTextChanged() {
            Qt.callLater(root.check);
        }

        target: root.deck.track ?? null
    }
    readonly property Connections deckConnection: Connections {
        function onBeatsChanged() {
            Qt.callLater(root.check);
        }
        function onLoadedChanged() {
            Qt.callLater(root.check);
        }
        function onRekordboxChanged() {
            Qt.callLater(root.check);
        }
        function onTrackUrlChanged() {
            Qt.callLater(root.check);
        }

        target: root.deck
    }

    Component.onCompleted: Qt.callLater(check)
    onStateChanged: {
        if (state !== "none") {
            console.info("Beat grid of", deck.group, "is", state === "rekordbox" ? "rekordbox's" : state === "working" ? "being matched to rekordbox's" : "Mixxx's (" + state + ")", decodeURIComponent(url));
        }
    }
}
