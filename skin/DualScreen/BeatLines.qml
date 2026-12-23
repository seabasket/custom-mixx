import Mixxx 1.0 as Mixxx
import QtQuick

// Lines at the beats of a deck, moving on the time scale of the waveforms.
// The first beat of every bar is red.
Item {
    id: root

    required property var deck
    required property real unit
    // The zoom of the waveform that this belongs to.
    required property real zoom
    // How high the other beats are, from the bottom. 0 leaves them out.
    property real beatHeight: 0
    readonly property real playMarkerX: Math.round(width * Mixxx.Config.waveformPlayMarkerPosition)
    // Mixxx draws 441 / zoom pixels for a second of sound, at any tempo.
    readonly property real pixelsPerSecond: 441 / Math.max(zoom, 0.1) / Math.max(rateControl.value, 0.01)
    readonly property real playedSeconds: deck.sampleRate > 0 ? position.playPosition * samplesControl.value / 2 / deck.sampleRate : 0
    // The first beat to draw. It moves in steps, so that most frames only move
    // the whole row.
    readonly property int firstBeat: deck.beats.length > 0 ? deck.indexAt(Math.floor((playedSeconds - playMarkerX / pixelsPerSecond) / 2) * 2) : 0

    // The time in the track at a place in this item.
    function secondsAt(x) {
        return (x - row.x) / pixelsPerSecond;
    }

    clip: true

    Mixxx.ControlProxy { id: rateControl; group: root.deck.group; key: "rate_ratio" }
    Mixxx.ControlProxy { id: samplesControl; group: root.deck.group; key: "track_samples" }
    // Follows the sound as closely as the waveforms do.
    Mixxx.SpinnyPosition {
        id: position

        group: root.deck.group
    }
    Item {
        id: row

        height: parent.height
        visible: root.deck.loaded
        x: Math.round(root.playMarkerX - root.playedSeconds * root.pixelsPerSecond)

        Repeater {
            // Enough for the widest zoom at a fast tempo.
            model: 128

            Rectangle {
                required property int index
                // Each line keeps its beat until that has left the screen.
                readonly property int beat: root.firstBeat + ((index - root.firstBeat) % 128 + 128) % 128
                readonly property bool startsBar: root.deck.numbers[beat] === 1

                anchors.bottom: parent.bottom
                color: startsBar ? "#ff2d2d" : "#9a9aa2"
                height: startsBar ? parent.height : root.beatHeight
                visible: beat < root.deck.beats.length && height > 0
                width: Math.max(1, Math.round((startsBar ? 3 : 1.5) * root.unit))
                // In the middle of the thin beat line of the waveform
                x: visible ? Math.round(root.deck.beats[beat] * root.pixelsPerSecond) - Math.floor(width / 2) : 0
            }
        }
    }
}
