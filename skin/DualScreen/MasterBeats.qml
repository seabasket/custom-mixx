import Mixxx 1.0 as Mixxx
import QtQml
import QtQml.WorkerScript
import QtQuick
import "BarNumbers.js" as BarNumbers

// Which deck is the master, and its beats. All decks share one of these.
Item {
    id: root

    readonly property var groups: ["[Channel1]", "[Channel2]", "[Channel3]", "[Channel4]"]
    // The deck that leads sync. While no deck does, the deck that has been
    // playing longest, as on Pioneer DJ players.
    property string group: groups[0]
    // Keep the player in a property: the track disappears along with it.
    readonly property var player: Mixxx.PlayerManager.getPlayer(group)
    readonly property var track: player?.currentTrack
    readonly property string trackUrl: loaded ? (track?.trackLocationUrl ?? "").toString() : ""
    readonly property bool loaded: decks.count > 0 && decks.objectAt(groups.indexOf(group)).loaded
    readonly property real sampleRate: decks.count > 0 ? decks.objectAt(groups.indexOf(group)).sampleRate : 0

    // When each beat is, in seconds, and its number in the bar, 1 to 4.
    property var beats: []
    property var numbers: []

    property var rekordbox: ({ times: [], numbers: [] })
    // How far a touch on the strip moved the first beat of the bar, per track.
    property var shifts: ({})

    function chooseMaster() {
        const states = [];
        for (let i = 0; i < decks.count; i++) {
            states.push(decks.objectAt(i));
        }
        const current = states.find(deck => deck.group === group);
        const next = states.find(deck => deck.leading) ?? (current?.playing ? current : null) ?? states.filter(deck => deck.playing).sort((a, b) => a.playingSince - b.playingSince)[0] ?? (current?.loaded ? current : null) ?? states.find(deck => deck.loaded);
        if (next) {
            group = next.group;
        }
    }
    function readBeats() {
        const model = track?.beatsModel;
        const positions = [];
        if (loaded && model && sampleRate > 0) {
            for (let i = 0; i < model.rowCount(); i++) {
                positions.push(model.get(i).framePosition / sampleRate);
            }
        }
        beats = positions;
        countBars();
    }
    function countBars() {
        const shift = shifts[trackUrl] ?? 0;
        numbers = BarNumbers.count(beats, rekordbox).map(number => (number - 1 + shift) % 4 + 1);
    }
    // Makes the given beat the first of its bar.
    function startBarAt(index) {
        if (index in numbers) {
            shifts[trackUrl] = ((shifts[trackUrl] ?? 0) + 5 - numbers[index]) % 4;
            countBars();
        }
    }

    visible: false

    Component.onCompleted: readBeats()
    onLoadedChanged: Qt.callLater(readBeats)
    onSampleRateChanged: Qt.callLater(readBeats)
    onTrackChanged: Qt.callLater(readBeats)
    onTrackUrlChanged: {
        rekordbox = { times: [], numbers: [] };
        Qt.callLater(readBeats);
        if (trackUrl) {
            worker.sendMessage({ url: trackUrl });
        }
    }

    Instantiator {
        id: decks

        model: root.groups

        delegate: QtObject {
            id: deck

            required property string modelData
            readonly property string group: modelData
            readonly property bool leading: leaderControl.value > 0
            readonly property bool loaded: loadedControl.value > 0
            readonly property bool playing: playControl.value > 0
            readonly property real sampleRate: sampleRateControl.value
            property real playingSince: 0
            readonly property Mixxx.ControlProxy leaderControl: Mixxx.ControlProxy { group: deck.group; key: "sync_leader" }
            readonly property Mixxx.ControlProxy loadedControl: Mixxx.ControlProxy { group: deck.group; key: "track_loaded" }
            readonly property Mixxx.ControlProxy playControl: Mixxx.ControlProxy { group: deck.group; key: "play" }
            readonly property Mixxx.ControlProxy sampleRateControl: Mixxx.ControlProxy { group: deck.group; key: "track_samplerate" }

            onLeadingChanged: Qt.callLater(root.chooseMaster)
            onLoadedChanged: Qt.callLater(root.chooseMaster)
            onPlayingChanged: {
                playingSince = Date.now();
                Qt.callLater(root.chooseMaster);
            }
        }
    }
    Connections {
        function onModelReset() {
            Qt.callLater(root.readBeats);
        }

        target: root.track?.beatsModel ?? null
    }
    WorkerScript {
        id: worker

        source: "rekordboxWorker.mjs"

        onMessage: message => {
            if (message.url === root.trackUrl) {
                root.rekordbox = message;
                root.countBars();
            }
        }
    }
}
