import Mixxx 1.0 as Mixxx
import QtQuick

// The memory cues and memory loops of a rekordbox track on the scrolling
// waveform, as CDJs show them: a red triangle at the top for a memory cue,
// and an orange band for a loop.
Item {
    id: root

    required property var deck
    required property var memory
    required property real unit
    required property real zoom
    readonly property real playMarkerX: Math.round(width * Mixxx.Config.waveformPlayMarkerPosition)
    // The same scale as BeatLines.qml
    readonly property real pixelsPerSecond: 441 / Math.max(zoom, 0.1) / Math.max(rateControl.value, 0.01)
    readonly property real playedSeconds: deck.sampleRate > 0 ? position.playPosition * samplesControl.value / 2 / deck.sampleRate : 0

    clip: true

    Mixxx.ControlProxy { id: rateControl; group: root.deck.group; key: "rate_ratio" }
    Mixxx.ControlProxy { id: samplesControl; group: root.deck.group; key: "track_samples" }
    Mixxx.SpinnyPosition {
        id: position

        group: root.deck.group
    }
    Item {
        height: parent.height
        visible: root.deck.loaded
        x: Math.round(root.playMarkerX - root.playedSeconds * root.pixelsPerSecond)

        Repeater {
            model: root.memory.loops

            Rectangle {
                required property var modelData

                color: "#33ff9a1f"
                height: parent.height
                width: Math.max(2, (modelData.end - modelData.time) * root.pixelsPerSecond)
                x: Math.round(modelData.time * root.pixelsPerSecond)

                Rectangle {
                    color: "#ff9a1f"
                    height: 4 * root.unit
                    width: parent.width
                }
            }
        }
        Repeater {
            model: root.memory.memoryCues

            Item {
                required property var modelData

                height: parent.height
                x: Math.round(modelData.time * root.pixelsPerSecond)

                Rectangle {
                    color: "#ff2d2d"
                    height: parent.height
                    opacity: 0.7
                    width: Math.max(1, Math.round(root.unit))
                }
                MemoryTriangle {
                    anchors.horizontalCenter: parent.left
                    size: 14 * root.unit
                }
            }
        }
    }
}
