import Mixxx 1.0 as Mixxx
import QtQuick

// Asks for a sound output when Mixxx started without one: the last one is not
// connected or did not open, or none was ever chosen.
Rectangle {
    id: root

    required property real unit
    readonly property bool opening: device !== null
    property string error: ""
    // The output that is being opened, and the sample rates left to try with it.
    property var device: null
    property var sampleRates: []

    signal done

    function findOutputs() {
        const manager = Mixxx.SoundManager;
        const apis = manager.getHostAPIList();
        if (!apis.includes(manager.getAPI()) && apis.length > 0) {
            manager.setAPI(apis[0]);
        }
        const isController = output => output.displayName.includes("DDJ");
        // Controllers first.
        return Array.from(manager.availableOutputDevices(manager.getAPI())).filter(output => output.channelCount >= 2).sort((a, b) => isController(b) - isController(a));
    }
    function choose(output) {
        const current = Mixxx.SoundManager.getSampleRate();
        error = "";
        device = output;
        sampleRates = [current, 48000, 44100, 96000].filter((rate, i, all) => all.indexOf(rate) === i);
        openDevice();
    }
    function openDevice() {
        const manager = Mixxx.SoundManager;
        const main = 0;
        const headphones = 1;
        manager.setSampleRate(sampleRates.shift());
        manager.clearOutputs();
        manager.addOutput(device, main, 0, 0);
        if (device.channelCount >= 4) {
            manager.addOutput(device, headphones, 2, 0);
        }
        manager.commit();
    }

    color: "#0b0b0d"

    Connections {
        function onCommitted(message) {
            if (!root.opening) {
                return;
            }
            if (!message) {
                root.device = null;
                root.done();
            } else if (root.sampleRates.length > 0) {
                Qt.callLater(root.openDevice);
            } else {
                root.error = `${root.device.displayName} did not open. Choose another one.`;
                root.device = null;
            }
        }

        target: Mixxx.SoundManager
    }
    // Keeps clicks away from the deck behind.
    MouseArea {
        anchors.fill: parent
    }
    Column {
        id: heading

        anchors.left: parent.left
        anchors.margins: 24 * root.unit
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 6 * root.unit

        Label {
            font.pixelSize: 32 * root.unit
            text: "Choose a sound output"
            width: parent.width
        }
        Label {
            color: root.error ? "#ff8b7a" : "#b0b0b6"
            font.pixelSize: 18 * root.unit
            text: root.opening ? `Opening ${root.device.displayName}` : root.error || "Your saved sound output was not found. If it is not listed here, plug it in and restart Mixxx."
            width: parent.width
        }
    }
    ListView {
        id: list

        anchors.bottom: skipButton.top
        anchors.left: parent.left
        anchors.margins: 24 * root.unit
        anchors.right: parent.right
        anchors.top: heading.bottom
        clip: true
        spacing: 10 * root.unit

        delegate: PanelButton {
            required property var modelData

            enabled: !root.opening
            text: modelData.displayName + (modelData.channelCount >= 4 ? " (with headphones)" : "")
            unit: root.unit
            width: list.width

            onClicked: root.choose(modelData)
        }

        Component.onCompleted: model = root.findOutputs()
    }
    PanelButton {
        id: skipButton

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: 24 * root.unit
        anchors.right: parent.right
        enabled: !root.opening
        text: "Continue without sound"
        unit: root.unit

        onClicked: root.done()
    }
}
