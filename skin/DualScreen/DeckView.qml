import Mixxx 1.0 as Mixxx
import Mixxx.Controls 1.0 as MixxxControls
import QtQuick
import "DeckColors.js" as DeckColors

// The selected deck.
Item {
    id: root

    required property string group
    required property var beats
    // The deck on the other screen to beat match with
    required property string otherGroup
    required property real unit
    property bool browsing: false
    readonly property var player: Mixxx.PlayerManager.getPlayer(group)
    readonly property var track: player?.currentTrack
    readonly property bool loaded: player?.isLoaded ?? false
    readonly property bool playing: playControl.value > 0
    readonly property color deckColor: DeckColors.forGroup(group)
    readonly property real remaining: durationControl.value * (1 - positionControl.value)
    readonly property bool ending: loaded && playing && remaining < 30

    signal trackLoaded

    // rekordbox's grid and key, or Mixxx's where there is none
    RekordboxBeats {
        id: rekordboxBeats

        deck: root.beats.deck(root.group)
    }
    // rekordbox's memory cues and loops, and the pads kept to its hot cues
    RekordboxCues {
        id: rekordboxCues

        deck: root.beats.deck(root.group)
    }

    Mixxx.ControlProxy { id: playControl; group: root.group; key: "play_indicator" }
    Mixxx.ControlProxy { id: durationControl; group: root.group; key: "duration" }
    Mixxx.ControlProxy { id: positionControl; group: root.group; key: "playposition" }
    Mixxx.ControlProxy { id: bpmControl; group: root.group; key: "bpm" }
    Mixxx.ControlProxy { id: rateControl; group: root.group; key: "rate_ratio" }
    Mixxx.ControlProxy { id: syncControl; group: root.group; key: "sync_enabled" }
    Mixxx.ControlProxy { id: leaderControl; group: root.group; key: "sync_leader" }
    Mixxx.ControlProxy { id: keylockControl; group: root.group; key: "keylock" }
    Mixxx.ControlProxy { id: quantizeControl; group: root.group; key: "quantize" }
    Mixxx.ControlProxy { id: slipControl; group: root.group; key: "slip_enabled" }
    Mixxx.ControlProxy { id: loopControl; group: root.group; key: "loop_enabled" }
    Mixxx.ControlProxy { id: loopSizeControl; group: root.group; key: "beatloop_size" }
    Mixxx.ControlProxy { id: jumpSizeControl; group: root.group; key: "beatjump_size" }
    Mixxx.ControlProxy { id: vuControl; group: root.group; key: "vu_meter" }
    Mixxx.ControlProxy {
        group: root.group
        key: "track_loaded"

        onValueChanged: {
            if (value > 0) {
                root.trackLoaded();
            }
        }
    }

    // Header
    Rectangle {
        id: header

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        color: "#17171b"
        height: 84 * root.unit

        Rectangle {
            id: badge

            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.top: parent.top
            color: root.deckColor
            width: height

            Label {
                anchors.centerIn: parent
                color: "#0b0b0d"
                font.bold: true
                font.pixelSize: 56 * root.unit
                text: DeckColors.number(root.group)
            }
        }
        Rectangle {
            anchors.fill: cover
            color: "#222227"
        }
        Image {
            id: cover

            anchors.bottom: parent.bottom
            anchors.left: badge.right
            anchors.top: parent.top
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            source: root.loaded ? (root.track?.coverArtUrl ?? "") : ""
            sourceSize.height: 168
            sourceSize.width: 168
            width: root.loaded ? height : 0
        }
        Column {
            anchors.left: cover.right
            anchors.leftMargin: 14 * root.unit
            anchors.right: timeLabel.left
            anchors.rightMargin: 14 * root.unit
            anchors.verticalCenter: parent.verticalCenter

            Label {
                font.bold: true
                font.pixelSize: (rekordboxBeats.usesMixxxAnalysis ? 24 : 26) * root.unit
                text: root.loaded ? (root.track?.title ?? "") : "No track loaded"
                width: parent.width
            }
            // The track has no rekordbox analysis, so its beats are Mixxx's.
            Row {
                spacing: 6 * root.unit
                visible: rekordboxBeats.usesMixxxAnalysis

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#ffb020"
                    height: 15 * root.unit
                    radius: height / 2
                    width: height

                    Label {
                        anchors.centerIn: parent
                        color: "#0b0b0d"
                        font.bold: true
                        font.pixelSize: 12 * root.unit
                        text: "!"
                    }
                }
                Label {
                    color: "#ffb020"
                    font.pixelSize: 14 * root.unit
                    text: rekordboxBeats.warning
                }
            }
            Label {
                color: "#b4b4ba"
                font.pixelSize: 19 * root.unit
                text: root.loaded ? (root.track?.artist ?? "") : ""
                width: parent.width
            }
        }
        Label {
            id: timeLabel

            anchors.right: parent.right
            anchors.rightMargin: 16 * root.unit
            anchors.verticalCenter: parent.verticalCenter
            color: root.ending ? "#ff5a4f" : "#f2f2f2"
            font.bold: true
            font.pixelSize: 48 * root.unit
            text: root.loaded ? "-" + DeckColors.time(root.remaining) : ""
        }
        MasterFrame {
            unit: root.unit
            visible: root.beats.master.group === root.group && root.loaded
        }
    }

    // The master's beats
    MasterBeatStrip {
        id: beatStrip

        anchors.left: waveformArea.left
        anchors.right: waveformArea.right
        anchors.top: header.bottom
        height: 34 * root.unit
        master: root.beats.master
        unit: root.unit
        visible: !root.browsing
        zoom: waveform.zoom
    }

    // Scrolling waveform
    Rectangle {
        id: waveformArea

        anchors.bottom: otherWaveform.top
        anchors.bottomMargin: Math.round(2 * root.unit)
        anchors.left: parent.left
        anchors.right: vuMeter.left
        anchors.top: beatStrip.bottom
        clip: true
        color: "#000000"

        WaveformDisplay {
            id: waveform

            anchors.fill: parent
            group: root.group
            visible: !root.browsing
        }
        BeatLines {
            anchors.fill: parent
            deck: root.beats.deck(root.group)
            unit: root.unit
            visible: !root.browsing
            zoom: waveform.zoom
        }
        MemoryMarks {
            anchors.fill: parent
            deck: root.beats.deck(root.group)
            memory: rekordboxCues
            unit: root.unit
            visible: !root.browsing
            zoom: waveform.zoom
        }
    }

    // The deck to beat match with
    MiniWaveform {
        id: otherWaveform

        anchors.bottom: overviewArea.top
        anchors.bottomMargin: 6 * root.unit
        anchors.left: waveformArea.left
        anchors.right: waveformArea.right
        deck: root.beats.deck(root.otherGroup)
        height: 48 * root.unit
        unit: root.unit
        visible: !root.browsing
        zoom: waveform.zoom
    }
    Rectangle {
        id: vuMeter

        anchors.bottom: otherWaveform.bottom
        anchors.right: parent.right
        anchors.top: beatStrip.top
        color: "#17171b"
        width: 14 * root.unit

        Rectangle {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            color: vuControl.value > 0.95 ? "#ff5a4f" : root.deckColor
            height: parent.height * Math.min(1, vuControl.value)
        }
    }

    // Whole-track overview
    Item {
        id: overviewArea

        anchors.bottom: statusRow.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 64 * root.unit

        MixxxControls.WaveformOverview {
            anchors.fill: parent
            channels: Mixxx.WaveformOverview.Channels.BothChannels
            colorHigh: "#D9D9D9"
            colorLow: "#85c85b"
            colorMid: "#01dcfc"
            group: root.group
            renderer: Mixxx.WaveformOverview.Renderer.RGB
        }
        Repeater {
            model: 8

            Hotcue {
                id: marker

                required property int index

                group: root.group
                hotcueNumber: index + 1

                Mixxx.ControlProxy {
                    id: markerPosition

                    group: root.group
                    key: "hotcue_" + marker.hotcueNumber + "_position"
                }
                Mixxx.ControlProxy {
                    id: samplesControl

                    group: root.group
                    key: "track_samples"
                }
                Rectangle {
                    color: marker.color
                    height: overviewArea.height
                    visible: marker.isSet && samplesControl.value > 0
                    width: 3 * root.unit
                    x: samplesControl.value > 0 ? overviewArea.width * markerPosition.value / samplesControl.value : 0
                }
            }
        }
        Rectangle {
            color: "#80000000"
            height: parent.height
            visible: root.loaded
            width: Math.max(0, Math.min(1, positionControl.value)) * parent.width
        }
        Rectangle {
            color: "#ffffff"
            height: parent.height
            visible: root.loaded
            width: 3 * root.unit
            x: positionControl.value * parent.width - width / 2
        }
        // rekordbox's memory loops and memory cues
        Repeater {
            model: rekordboxCues.loops

            Rectangle {
                required property var modelData

                color: "#ff9a1f"
                height: 7 * root.unit
                visible: durationControl.value > 0
                width: Math.max(3 * root.unit, overviewArea.width * (modelData.end - modelData.time) / durationControl.value)
                x: overviewArea.width * modelData.time / durationControl.value
            }
        }
        Repeater {
            model: rekordboxCues.memoryCues

            Item {
                required property var modelData

                height: overviewArea.height
                visible: durationControl.value > 0
                x: overviewArea.width * modelData.time / durationControl.value

                Rectangle {
                    color: "#ff2d2d"
                    height: parent.height
                    opacity: 0.6
                    width: Math.max(1, Math.round(root.unit))
                }
                MemoryTriangle {
                    anchors.horizontalCenter: parent.left
                    size: 16 * root.unit
                }
            }
        }
        MouseArea {
            anchors.fill: parent

            onClicked: mouse => {
                // Never jump a playing deck on a stray touch.
                if (!root.loaded || root.playing) {
                    return;
                }
                // A touch on a memory cue or loop calls it, as CALL does on a CDJ.
                const xOf = time => width * time / Math.max(1, durationControl.value);
                const reach = 18 * root.unit;
                const nearest = (cues, place) => cues.reduce((best, cue) => {
                    const distance = Math.abs(xOf(place(cue)) - mouse.x);
                    return distance < reach && (!best || distance < best.distance) ? { cue: cue, distance: distance } : best;
                }, null);
                const cue = nearest(rekordboxCues.memoryCues, cue => cue.time);
                const loop = nearest(rekordboxCues.loops, cue => cue.time);
                if (cue && (!loop || cue.distance <= loop.distance)) {
                    rekordboxCues.callMemoryCue(cue.cue);
                } else if (loop) {
                    rekordboxCues.callLoop(loop.cue);
                } else {
                    positionControl.value = mouse.x / width;
                }
            }
        }
    }

    // Tempo, loop and mode states
    Item {
        id: statusRow

        anchors.bottom: pads.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 76 * root.unit

        Row {
            anchors.left: parent.left
            anchors.leftMargin: 16 * root.unit
            anchors.verticalCenter: parent.verticalCenter
            spacing: 26 * root.unit

            Label {
                anchors.verticalCenter: parent.verticalCenter
                font.bold: true
                font.pixelSize: 44 * root.unit
                text: root.loaded ? bpmControl.value.toFixed(1) : "---.-"
            }
            Repeater {
                model: [
                    { name: "Tempo", value: ((rateControl.value - 1) * 100).toFixed(2) + "%", on: false },
                    { name: "Key", value: root.loaded ? (root.track?.keyText || "-") : "-", on: false },
                    { name: "Loop", value: root.beatCount(loopSizeControl.value), on: loopControl.value > 0 },
                    { name: "Jump", value: root.beatCount(jumpSizeControl.value), on: false }
                ]

                Column {
                    required property var modelData

                    anchors.verticalCenter: parent.verticalCenter

                    Label {
                        color: "#b4b4ba"
                        font.pixelSize: 15 * root.unit
                        text: parent.modelData.name
                    }
                    Label {
                        color: parent.modelData.on ? "#5fe07a" : "#f2f2f2"
                        font.bold: true
                        font.pixelSize: 24 * root.unit
                        text: parent.modelData.value
                    }
                }
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 16 * root.unit
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8 * root.unit

            Repeater {
                model: [
                    { name: leaderControl.value > 0 ? "Leader" : "Sync", on: syncControl.value > 0 },
                    { name: "Key lock", on: keylockControl.value > 0 },
                    { name: "Quantize", on: quantizeControl.value > 0 },
                    { name: "Slip", on: slipControl.value > 0 }
                ]

                Rectangle {
                    required property var modelData

                    color: modelData.on ? root.deckColor : "#222227"
                    height: 34 * root.unit
                    radius: 4 * root.unit
                    width: stateLabel.implicitWidth + 20 * root.unit

                    Label {
                        id: stateLabel

                        anchors.centerIn: parent
                        color: parent.modelData.on ? "#0b0b0d" : "#8a8a90"
                        font.pixelSize: 16 * root.unit
                        text: parent.modelData.name
                    }
                }
            }
        }
    }

    // Hot cues in the same 4 x 2 order as the pads
    Grid {
        id: pads

        readonly property real gap: 6 * root.unit

        anchors.bottom: parent.bottom
        anchors.bottomMargin: gap
        anchors.left: parent.left
        anchors.leftMargin: gap
        anchors.right: parent.right
        anchors.rightMargin: gap
        columns: 4
        spacing: gap

        Repeater {
            model: 8

            Rectangle {
                id: pad

                required property int index

                border.color: hotcue.isSet ? hotcue.color : "#2a2a30"
                border.width: 2
                color: hotcue.isSet ? Qt.darker(hotcue.color, 2.6) : "transparent"
                height: 44 * root.unit
                radius: 4 * root.unit
                width: (pads.width - 3 * pads.gap) / 4

                Hotcue {
                    id: hotcue

                    group: root.group
                    hotcueNumber: pad.index + 1
                }
                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: 12 * root.unit
                    anchors.verticalCenter: parent.verticalCenter
                    color: hotcue.isSet ? "#ffffff" : "#6a6a70"
                    font.bold: true
                    font.pixelSize: 20 * root.unit
                    text: "ABCDEFGH".charAt(pad.index)
                }
                MouseArea {
                    anchors.fill: parent

                    onPressed: hotcue.activate = 1
                    onReleased: hotcue.activate = 0
                    onCanceled: hotcue.activate = 0
                }
            }
        }
    }

    function beatCount(size) {
        return size >= 1 ? size.toString() : "1/" + Math.round(1 / size);
    }
}
