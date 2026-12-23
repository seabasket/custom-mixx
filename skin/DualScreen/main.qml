import Mixxx 1.0 as Mixxx
import QtQuick
import QtQuick.Controls
import QtQuick.Window

// One Mixxx, two windows: the root window is the left screen, rightWindow is
// the right screen.
ApplicationWindow {
    id: root

    readonly property var availableScreens: Qt.application.screens
    // With three or more displays (a laptop plus the two deck screens), leave
    // the first one alone.
    readonly property int firstScreen: availableScreens.length > 2 ? 1 : 0
    readonly property bool dualScreens: availableScreens.length > 1
    readonly property bool swapScreens: swapControl.value > 0
    readonly property bool decksReady: (numDecksLoader.item?.numDecks ?? 0) >= 4

    function placeWindow(window, side) {
        if (!Mixxx.Core.ready) {
            return;
        }
        const slot = swapScreens ? 1 - side : side;
        const target = availableScreens[dualScreens ? firstScreen + slot : 0];
        if (Mixxx.Config.configStartInFullscreenKey && dualScreens) {
            // A window only changes display while it is not full screen.
            window.visibility = Window.Windowed;
            window.screen = target;
            window.x = target.virtualX;
            window.y = target.virtualY;
            window.width = target.width;
            window.height = target.height;
            window.visibility = Window.FullScreen;
            return;
        }
        window.visibility = Window.Windowed;
        window.screen = target;
        if (dualScreens) {
            window.width = Math.min(1024, target.width);
            window.height = Math.round(window.width * 600 / 1024);
            window.x = target.virtualX + (target.width - window.width) / 2;
            window.y = target.virtualY + (target.height - window.height) / 2;
        } else {
            // One display: put the windows side by side.
            const width = Math.min(1024, Math.floor(target.width / 2));
            window.width = width;
            window.height = Math.round(width * 600 / 1024);
            window.x = target.virtualX + slot * width;
            window.y = target.virtualY + 40;
        }
    }
    function placeWindows() {
        placeWindow(root, 0);
        placeWindow(rightWindow, 1);
    }

    color: "#000000"
    height: 600
    title: "Mixxx - left decks"
    visible: true
    width: 1024

    Component.onCompleted: placeWindows()
    onAvailableScreensChanged: Qt.callLater(placeWindows)
    onClosing: Qt.quit()
    onSwapScreensChanged: Qt.callLater(placeWindows)

    // Created here, before Mixxx opens the controllers, so that a controller
    // mapping can use them:
    //   dual_left_layer   0 = deck 1, 1 = deck 3
    //   dual_right_layer  0 = deck 2, 1 = deck 4
    //   dual_browse_left / dual_browse_right  1 = that screen shows the library
    Mixxx.SkinControlCreator { group: "[Skin]"; key: "dual_left_layer" }
    Mixxx.SkinControlCreator { group: "[Skin]"; key: "dual_right_layer" }
    Mixxx.SkinControlCreator { group: "[Skin]"; key: "dual_browse_left" }
    Mixxx.SkinControlCreator { group: "[Skin]"; key: "dual_browse_right" }
    Mixxx.SkinControlCreator { group: "[Skin]"; key: "dual_swap_screens"; persist: true; defaultValue: 0.0 }
    // Set by the DDJ-FLX4 mapping: there is no deck 3 or 4 to switch to.
    Mixxx.SkinControlCreator { group: "[Skin]"; key: "dual_two_decks" }
    // Expected by the shared waveform.
    Mixxx.SkinControlCreator { group: "[Skin]"; key: "show_intro_outro_cues"; persist: true; defaultValue: 1.0 }

    Updater {
        id: versionUpdater
    }
    Connections {
        function onConfigStartInFullscreenKeyChanged() {
            Qt.callLater(root.placeWindows);
        }

        // Mixxx has no settings to offer before it is ready.
        target: Mixxx.Core.ready ? Mixxx.Config : null
    }
    Mixxx.ControlProxy {
        id: swapControl

        group: "[Skin]"
        key: "dual_swap_screens"
    }
    // Mixxx creates its own controls after this file is loaded, so look this
    // one up only when it is ready.
    Loader {
        id: numDecksLoader

        active: Mixxx.Core.ready

        sourceComponent: Item {
            readonly property real numDecks: numDecksControl.value

            Mixxx.ControlProxy {
                id: numDecksControl

                group: "[App]"
                key: "num_decks"

                Component.onCompleted: value = 4
            }
        }
    }
    Connections {
        function onReadyChanged() {
            root.placeWindows();
            soundPanelLoader.active = Mixxx.Core.ready && !soundPanelLoader.hasMainOutput();
        }

        target: Mixxx.Core
    }

    // The deck screens look up their controls when they are created, so they
    // wait until Mixxx has all of them.
    component ScreenLoader: Rectangle {
        id: screenLoader

        property alias item: loader.item
        property alias sourceComponent: loader.sourceComponent

        anchors.fill: parent
        color: "#0b0b0d"

        Label {
            anchors.centerIn: parent
            color: "#8a8a90"
            font.pixelSize: 24
            text: "Starting"
            visible: !loader.item
        }
        Loader {
            id: loader

            active: masterBeatsLoader.item !== null && usbBrowserLoader.item !== null
            anchors.fill: parent
        }
    }

    Loader {
        id: masterBeatsLoader

        active: root.decksReady

        sourceComponent: MasterBeats {}
    }
    Loader {
        id: usbBrowserLoader

        active: root.decksReady

        sourceComponent: UsbBrowser {}
    }
    ScreenLoader {
        id: leftScreen

        sourceComponent: DeckScreen {
            browseKey: "dual_browse_left"
            groups: ["[Channel1]", "[Channel3]"]
            layerKey: "dual_left_layer"
            masterBeats: masterBeatsLoader.item
            otherBrowseKey: "dual_browse_right"
            otherGroup: rightScreen.item?.group ?? "[Channel2]"
            updater: versionUpdater
            usbBrowser: usbBrowserLoader.item
        }
    }
    Loader {
        id: soundPanelLoader

        function hasMainOutput() {
            const manager = Mixxx.SoundManager;
            const main = 0;
            return Array.from(manager.availableOutputDevices(manager.getAPI())).some(output => Array.from(output.connections(manager)).some(connection => connection.type === main));
        }

        active: false
        anchors.fill: parent

        sourceComponent: SoundPanel {
            unit: height / 600

            onDone: soundPanelLoader.active = false
        }
    }
    Window {
        id: rightWindow

        color: "#000000"
        height: 600
        title: "Mixxx - right decks"
        // Independent of the left window, or window managers keep them together.
        transientParent: null
        visible: true
        width: 1024

        onClosing: Qt.quit()

        ScreenLoader {
            id: rightScreen

            sourceComponent: DeckScreen {
                browseKey: "dual_browse_right"
                groups: ["[Channel2]", "[Channel4]"]
                layerKey: "dual_right_layer"
                masterBeats: masterBeatsLoader.item
                otherBrowseKey: "dual_browse_left"
                otherGroup: leftScreen.item?.group ?? "[Channel1]"
                updater: versionUpdater
                usbBrowser: usbBrowserLoader.item
            }
        }
    }
}
