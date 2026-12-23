import Mixxx 1.0 as Mixxx
import Mixxx.Controls 1.0 as MixxxControls
import QtQuick

// A small waveform of another deck, to beat match with the main one next to
// it. Both move on the same time scale. It ignores touches, so that nobody
// scratches the wrong deck.
Rectangle {
    id: root

    required property var deck
    required property real unit
    // The zoom of the main waveform.
    required property real zoom

    clip: true
    color: "#000000"

    MixxxControls.WaveformDisplay {
        anchors.fill: parent
        backgroundColor: "transparent"
        frameRate: Mixxx.Config.waveformFrameRate
        group: root.deck.group
        options: Mixxx.Config.waveformOptions
        zoom: root.zoom

        Mixxx.WaveformRendererRGB {
            axesColor: "#a1a1a1a1"
            gainAll: Mixxx.Config.waveformVisualGainAll
            gainHigh: Mixxx.Config.waveformVisualGainHigh
            gainLow: Mixxx.Config.waveformVisualGainLow
            gainMid: Mixxx.Config.waveformVisualGainMedium
            highColor: "#D5C2A2"
            lowColor: "#2154D7"
            midColor: "#97632D"
        }
        Mixxx.WaveformRendererBeat {
            color: "#d0d0d0"
        }
        // Only the play marker
        Mixxx.WaveformRendererMark {
            playMarkerBackground: "#D9D9D9"
            playMarkerColor: "#D9D9D9"
            playMarkerPosition: Mixxx.Config.waveformPlayMarkerPosition
        }
    }
    BeatLines {
        anchors.fill: parent
        deck: root.deck
        unit: root.unit
        zoom: root.zoom
    }
    DeckTag {
        group: root.deck.group
        unit: root.unit
    }
}
