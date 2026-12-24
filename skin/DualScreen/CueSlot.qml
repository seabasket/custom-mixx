import Mixxx 1.0 as Mixxx
import QtQml

// One hot cue of a deck, to read and change it from the screens.
QtObject {
    id: root

    required property string group
    required property int number
    readonly property bool isSet: statusControl.value > 0
    // In samples of both channels, as Mixxx counts them
    readonly property real position: positionControl.value

    function clear() {
        clearControl.value = 1;
        clearControl.value = 0;
    }
    // Makes a hot cue at the given place, in samples.
    function setAt(samples, color) {
        setControl.value = 1;
        setControl.value = 0;
        positionControl.value = samples;
        if (color !== null && color !== undefined) {
            colorControl.value = color;
        }
    }

    readonly property Mixxx.ControlProxy statusControl: Mixxx.ControlProxy { group: root.group; key: "hotcue_" + root.number + "_status" }
    readonly property Mixxx.ControlProxy positionControl: Mixxx.ControlProxy { group: root.group; key: "hotcue_" + root.number + "_position" }
    readonly property Mixxx.ControlProxy setControl: Mixxx.ControlProxy { group: root.group; key: "hotcue_" + root.number + "_set" }
    readonly property Mixxx.ControlProxy clearControl: Mixxx.ControlProxy { group: root.group; key: "hotcue_" + root.number + "_clear" }
    readonly property Mixxx.ControlProxy colorControl: Mixxx.ControlProxy { group: root.group; key: "hotcue_" + root.number + "_color" }
}
