import Mixxx 1.0 as Mixxx
import QtQml
import QtQuick
import "BarNumbers.js" as BarNumbers

// The beats of the track on one deck.
QtObject {
    id: root

    required property string group
    // Keep the player in a property: the track disappears along with it.
    readonly property var player: Mixxx.PlayerManager.getPlayer(group)
    readonly property var track: player?.currentTrack
    readonly property string trackUrl: loaded ? (track?.trackLocationUrl ?? "").toString() : ""
    readonly property bool leading: leaderControl.value > 0
    readonly property bool loaded: loadedControl.value > 0
    readonly property bool playing: playControl.value > 0
    property real playingSince: 0
    readonly property real sampleRate: sampleRateControl.value

    // When each beat is, in seconds, and its number in the bar, 1 to 4.
    property var beats: []
    property var numbers: []

    // The beat numbers and cues from a rekordbox stick, if the track is on one.
    // url says which track they are for.
    property var rekordbox: ({ times: [], numbers: [], url: "", shift: 0, key: "" })
    readonly property bool hasRekordbox: rekordbox.url === trackUrl && trackUrl !== ""
    readonly property var cues: hasRekordbox && rekordbox.cues ? rekordbox.cues : ({ hotCues: [], memoryCues: [], loops: [], found: false })
    // Whether rekordbox analyzed the track: its beats are on the stick.
    readonly property bool hasRekordboxGrid: hasRekordbox && rekordbox.times.length > 1
    // How much later the beats and cues of the stick are in Mixxx, in seconds,
    // as Mixxx's own rekordbox import moves them.
    readonly property real cueOffset: hasRekordbox ? (rekordbox.shift ?? 0) : 0
    // How far a touch moved the first beat of the bar, for each track.
    property var shifts: ({})

    // The leading, playing or loaded state changed.
    signal deckChanged

    readonly property Mixxx.ControlProxy leaderControl: Mixxx.ControlProxy { group: root.group; key: "sync_leader" }
    readonly property Mixxx.ControlProxy loadedControl: Mixxx.ControlProxy { group: root.group; key: "track_loaded" }
    readonly property Mixxx.ControlProxy playControl: Mixxx.ControlProxy { group: root.group; key: "play" }
    readonly property Mixxx.ControlProxy sampleRateControl: Mixxx.ControlProxy { group: root.group; key: "track_samplerate" }
    readonly property Connections beatsConnection: Connections {
        function onModelReset() {
            Qt.callLater(root.readBeats);
        }

        target: root.track?.beatsModel ?? null
    }

    // The first beat at or after the given time.
    function indexAt(seconds) {
        let low = 0;
        let high = beats.length;
        while (low < high) {
            const middle = (low + high) >> 1;
            if (beats[middle] < seconds) {
                low = middle + 1;
            } else {
                high = middle;
            }
        }
        return low;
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
    // Makes the beat nearest to the given time the first of its bar.
    function startBarNear(seconds) {
        const next = indexAt(seconds);
        const previous = next - 1;
        const isPreviousNearer = previous >= 0 && (next >= beats.length || seconds - beats[previous] < beats[next] - seconds);
        const beat = isPreviousNearer ? previous : next;
        if (beat in numbers) {
            shifts[trackUrl] = ((shifts[trackUrl] ?? 0) + 5 - numbers[beat]) % 4;
            countBars();
        }
    }

    Component.onCompleted: readBeats()
    onLeadingChanged: deckChanged()
    onLoadedChanged: {
        Qt.callLater(readBeats);
        deckChanged();
    }
    onPlayingChanged: {
        playingSince = Date.now();
        deckChanged();
    }
    onSampleRateChanged: Qt.callLater(readBeats)
    onTrackChanged: Qt.callLater(readBeats)
}
