import Mixxx 1.0 as Mixxx
import QtQuick

// The master's beats, on the same time scale as the waveform below: where a
// line meets a beat of the waveform, the two will play together. The first
// beat of every bar is red.
Rectangle {
    id: root

    required property var master
    required property real unit
    // The zoom of the waveform below.
    required property real zoom
    readonly property real playMarkerX: Math.round(width * Mixxx.Config.waveformPlayMarkerPosition)
    // Mixxx draws 441 / zoom pixels for a second of sound, at any tempo.
    readonly property real pixelsPerSecond: 441 / Math.max(zoom, 0.1) / Math.max(rateControl.value, 0.01)
    readonly property real masterSeconds: master.sampleRate > 0 ? position.playPosition * samplesControl.value / 2 / master.sampleRate : 0
    // The first beat to draw. It moves in steps, so that most frames only move
    // the whole row.
    readonly property int firstBeat: indexAt(Math.floor((masterSeconds - playMarkerX / pixelsPerSecond) / 2) * 2)

    // The first beat at or after the given time.
    function indexAt(seconds) {
        const beats = master.beats;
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

    clip: true
    color: "#101014"

    Mixxx.ControlProxy { id: rateControl; group: root.master.group; key: "rate_ratio" }
    Mixxx.ControlProxy { id: samplesControl; group: root.master.group; key: "track_samples" }
    // Follows the sound as exactly as the waveforms do.
    Mixxx.SpinnyPosition {
        id: position

        group: root.master.group
    }

    Item {
        id: row

        height: parent.height
        visible: root.master.loaded
        x: Math.round(root.playMarkerX - root.masterSeconds * root.pixelsPerSecond)

        Repeater {
            // Enough for the widest zoom at a fast tempo.
            model: 128

            Rectangle {
                id: line

                required property int index
                // Each line keeps its beat until that has left the strip.
                readonly property int beat: root.firstBeat + ((index - root.firstBeat) % 128 + 128) % 128
                readonly property bool startsBar: root.master.numbers[beat] === 1

                anchors.bottom: parent.bottom
                color: startsBar ? "#ff2d2d" : "#9a9aa2"
                height: startsBar ? parent.height : parent.height * 0.55
                visible: beat < root.master.beats.length
                width: Math.max(1, Math.round((startsBar ? 4 : 2) * root.unit))
                // Starts where the thin beat line of the waveform does.
                x: visible ? Math.round(root.master.beats[beat] * root.pixelsPerSecond) : 0
            }
        }
    }
    Rectangle {
        anchors.bottom: parent.bottom
        anchors.top: parent.top
        color: "#f2f2f2"
        width: Math.max(1, Math.round(root.unit))
        x: root.playMarkerX
    }
    DeckTag {
        group: root.master.group
        unit: root.unit
        visible: root.master.loaded
    }
    // Touch a beat to make it the first of the bar.
    MouseArea {
        anchors.fill: parent

        onClicked: mouse => {
            const beats = root.master.beats;
            const seconds = (mouse.x - row.x) / root.pixelsPerSecond;
            const next = root.indexAt(seconds);
            const previous = next - 1;
            const isPreviousNearer = previous >= 0 && (next >= beats.length || seconds - beats[previous] < beats[next] - seconds);
            root.master.startBarAt(isPreviousNearer ? previous : next);
        }
    }
}
