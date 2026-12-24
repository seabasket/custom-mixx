import Mixxx 1.0 as Mixxx
import QtQml
import QtQuick

// The cues of a track on a rekordbox stick. Mixxx's own import puts memory
// cues and memory loops on the pads after the hot cues, where a DJ used to CDJs
// does not expect them, and a track loaded straight from the stick's files
// comes without any. This keeps the pads to rekordbox's hot cues, and gives the
// memory cues and loops to the waveforms, where they can be called.
Item {
    id: root

    required property var deck
    readonly property string group: deck.group
    readonly property var cues: deck.cues
    readonly property real samplesPerSecond: 2 * Math.max(1, deck.sampleRate)
    // The memory cues and loops, at their times in Mixxx, in seconds
    readonly property var memoryCues: cues.memoryCues.map(cue => ({ time: cue.time + deck.cueOffset, color: cue.color, comment: cue.comment }))
    readonly property var loops: cues.loops.map(cue => ({ time: cue.time + deck.cueOffset, end: cue.end + deck.cueOffset, color: cue.color, comment: cue.comment }))
    // The track whose pads have been put in order
    property string tidiedUrl: ""

    visible: false

    Mixxx.ControlProxy { id: playControl; group: root.group; key: "play" }
    Mixxx.ControlProxy { id: positionControl; group: root.group; key: "playposition" }
    Mixxx.ControlProxy { id: durationControl; group: root.group; key: "duration" }
    Mixxx.ControlProxy { id: samplesControl; group: root.group; key: "track_samples" }
    Mixxx.ControlProxy { id: cueSetControl; group: root.group; key: "cue_set" }
    Mixxx.ControlProxy { id: loopStartControl; group: root.group; key: "loop_start_position" }
    Mixxx.ControlProxy { id: loopEndControl; group: root.group; key: "loop_end_position" }
    Mixxx.ControlProxy { id: loopEnabledControl; group: root.group; key: "loop_enabled" }
    Mixxx.ControlProxy { id: reloopControl; group: root.group; key: "reloop_toggle" }

    Instantiator {
        id: slots

        model: 8

        delegate: CueSlot {
            required property int index

            group: root.group
            number: index + 1
        }
    }

    function slot(number) {
        return slots.objectAt(number - 1);
    }
    function isMemoryPlace(seconds) {
        return memoryCues.concat(loops).some(cue => Math.abs(cue.time - seconds) < 0.03);
    }
    function tidyPads() {
        const url = deck.trackUrl;
        if (!deck.hasRekordbox || !cues.found || url === tidiedUrl || samplesControl.value <= 0 || slots.count < 8) {
            return;
        }
        tidiedUrl = url;
        const hotNumbers = cues.hotCues.map(cue => cue.number);
        for (let number = 1; number <= 8; number++) {
            const pad = slot(number);
            if (pad.isSet && !hotNumbers.includes(number) && isMemoryPlace(pad.position / samplesPerSecond)) {
                pad.clear();
            }
        }
        // A track loaded from the stick's files: give it rekordbox's hot cues.
        const imported = cues.hotCues.some(cue => cue.number <= 8 && slot(cue.number).isSet);
        if (imported || playControl.value > 0) {
            return;
        }
        const startedAt = positionControl.value;
        for (const cue of cues.hotCues) {
            if (cue.number <= 8) {
                slot(cue.number).setAt(Math.round((cue.time + deck.cueOffset) * samplesPerSecond / 2) * 2, cue.color);
            }
        }
        positionControl.value = startedAt;
    }
    // Calls a memory cue, as CALL does on a CDJ: the track goes there and it
    // becomes the cue point. Only while the deck is stopped.
    function callMemoryCue(cue) {
        if (playControl.value > 0 || durationControl.value <= 0) {
            return;
        }
        positionControl.value = cue.time / durationControl.value;
        cueSetControl.value = 1;
        cueSetControl.value = 0;
    }
    // Calls a memory loop: the track goes to its start and the loop is on.
    function callLoop(cue) {
        if (playControl.value > 0 || durationControl.value <= 0) {
            return;
        }
        positionControl.value = cue.time / durationControl.value;
        loopStartControl.value = Math.round(cue.time * samplesPerSecond / 2) * 2;
        loopEndControl.value = Math.round(cue.end * samplesPerSecond / 2) * 2;
        if (loopEnabledControl.value <= 0) {
            reloopControl.value = 1;
            reloopControl.value = 0;
        }
    }

    onCuesChanged: Qt.callLater(tidyPads)
    Connections {
        function onValueChanged() {
            Qt.callLater(root.tidyPads);
        }

        target: samplesControl
    }
}
