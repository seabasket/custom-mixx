import Mixxx 1.0 as Mixxx
import QtQuick
import "DeckColors.js" as DeckColors
import "TrackOrder.mjs" as TrackOrder

// Browses a player's USB stick the way a CDJ does: its playlists and all its
// tracks, read straight from the stick. The knob turns through a list and
// pushes into it, Back goes up. At the top are both sticks and Mixxx's own
// library.
Rectangle {
    id: root

    required property real unit
    required property var sticks
    // The deck that a track loads into
    required property string group
    // The levels gone through, the last one shown. Each has a kind, a title,
    // its rows, the stick root and what else it needs to be read again, and the
    // order { role, descending } its songs were put in, if any.
    property var levels: []
    readonly property var level: levels.length > 0 ? levels[levels.length - 1] : null
    property int currentIndex: 0
    property string message: ""
    readonly property bool inMixxx: level?.kind === "mixxx"
    // In Mixxx's library, the knob moves through the tracks, or else the folders on the left.
    property bool mixxxTracks: false
    readonly property var player: Mixxx.PlayerManager.getPlayer(group)

    signal closeRequested

    // Track ids to tracks, for each stick
    property var tracksById: ({})

    function stickPlayer(stickRoot) {
        return sticks.rootOf(1) === stickRoot ? 1 : sticks.rootOf(2) === stickRoot ? 2 : 0;
    }
    function trackRow(track, stickRoot) {
        return {
            kind: "track",
            label: track.title,
            detail: track.artist,
            genre: track.genre,
            bpm: track.bpm,
            key: track.key,
            seconds: track.seconds,
            url: stickRoot + track.path.split("/").map(encodeURIComponent).join("/")
        };
    }
    function libraryOf(stickRoot) {
        return sticks.libraries[stickRoot] ?? null;
    }
    function byId(stickRoot) {
        const library = libraryOf(stickRoot);
        if (!library) {
            return {};
        }
        if (tracksById[stickRoot]?.library !== library) {
            const tracks = {};
            library.tracks.forEach(track => {
                tracks[track.id] = track;
            });
            tracksById[stickRoot] = { library: library, tracks: tracks };
        }
        return tracksById[stickRoot].tracks;
    }
    // The rows of a level, read again from the stick's library.
    function rowsOf(item) {
        const library = libraryOf(item.root);
        switch (item.kind) {
        case "sources":
            return [1, 2].map(number => ({
                kind: "stick",
                player: number,
                label: "USB " + number,
                detail: sticks.nameOf(number) ? sticks.nameOf(number) + (sticks.formatOf(number) === "serato" ? " (Serato)" : "") : "No stick"
            })).concat([{ kind: "mixxx", label: "Mixxx library", detail: "Mixxx's tracks, playlists and crates" }]);
        case "stick":
            if (!library) {
                return [];
            }
            return [{ kind: "all", label: "All tracks", detail: library.tracks.length + " tracks" }].concat(folderRows(library, 0), [filesRow(item.root)]);
        case "folder":
            // A Serato crate can have both crates and tracks in it.
            return library ? folderRows(library, item.id).concat(playlistRows(library, item)) : [];
        case "playlist":
            return library ? playlistRows(library, item) : [];
        case "all":
            return library ? trackRows(library.tracks, item) : [];
        case "files": {
            // The stick's own folders and files, also those rekordbox never saw
            const lister = fileLister.item;
            if (!lister || lister.folder.toString() !== item.url) {
                return [];
            }
            return lister.entries.filter(entry => !["PIONEER", "_Serato_", "System Volume Information"].includes(entry.name)).map(entry => entry.folder ? {
                kind: "files",
                label: entry.name,
                detail: "Folder",
                url: entry.url
            } : {
                kind: "file",
                label: entry.name,
                detail: "",
                url: entry.url
            });
        }
        }
        return [];
    }
    function playlistRows(library, item) {
        const tracks = byId(item.root);
        return trackRows((library.entries[item.id] ?? []).map(id => tracks[id]).filter(track => track), item);
    }
    function trackRows(tracks, item) {
        const ordered = item.order ? TrackOrder.sortTracks(tracks, item.order.role, item.order.descending) : tracks;
        return ordered.map(track => trackRow(track, item.root));
    }
    function sortBy(role) {
        const updated = Object.assign({}, level, { order: TrackOrder.nextOrder(level.order, role) });
        updated.rows = rowsOf(updated);
        levels = levels.slice(0, -1).concat([updated]);
        currentIndex = 0;
        list.positionViewAtBeginning();
    }
    function filesRow(stickRoot) {
        return { kind: "files", label: "Folders", detail: "Every file on the stick, also ones rekordbox has not analyzed", url: stickRoot };
    }
    // Lists a folder for a level of files; its rows come when the list is read.
    function listFiles(url) {
        if (fileLister.item) {
            fileLister.item.folder = url;
        } else {
            fileLister.setSource("FileList.qml", { folder: url });
        }
    }
    function folderRows(library, parent) {
        return library.playlists.filter(playlist => playlist.parent === parent).map(playlist => ({
            kind: playlist.folder ? "folder" : "playlist",
            id: playlist.id,
            label: playlist.name,
            detail: playlist.folder ? "Folder" : (library.entries[playlist.id]?.length ?? 0) + " tracks"
        }));
    }
    function makeLevel(kind, title, stickRoot, id, url) {
        const item = { kind: kind, title: title, root: stickRoot, id: id, index: 0, url: url ?? "" };
        if (kind === "files") {
            listFiles(item.url);
        }
        item.rows = rowsOf(item);
        return item;
    }
    function sourcesLevel() {
        return makeLevel("sources", "Sources", "", 0);
    }
    function stickLevel(number) {
        const stickRoot = sticks.rootOf(number);
        sticks.readLibrary(stickRoot);
        return makeLevel("stick", "USB " + number + " " + sticks.nameOf(number), stickRoot, 0);
    }
    function show(newLevels, index) {
        mixxxTracks = false;
        levels = newLevels;
        currentIndex = Math.max(0, Math.min(index, (level?.rows.length ?? 1) - 1));
    }
    // Shows the top of a player's stick, or the sources if it has none.
    function openPlayer(number) {
        if (!sticks.rootOf(number)) {
            show([sourcesLevel()], number - 1);
            say("No USB stick for player " + number + ".");
            return;
        }
        show([sourcesLevel(), stickLevel(number)], 0);
    }
    // Opens a player's stick unless it is already shown.
    function openPlayerIfOther(number) {
        const stickRoot = sticks.rootOf(number);
        if (stickRoot ? levels.length < 2 || levels[1].root !== stickRoot : levels.length < 2) {
            openPlayer(number);
        }
    }
    function say(text) {
        message = text;
        messageTimer.restart();
    }
    function turn(steps) {
        if (inMixxx) {
            // These move the selection without the library having keyboard focus.
            nudge(mixxxTracks ? selectTrackControl : selectFolderControl, steps);
            return;
        }
        const count = level?.rows.length ?? 0;
        if (count > 0) {
            currentIndex = Math.max(0, Math.min(count - 1, currentIndex + steps));
        }
    }
    function enter(item) {
        levels[levels.length - 1].index = currentIndex;
        show(levels.concat([item]), 0);
    }
    function push() {
        if (inMixxx) {
            if (mixxxTracks) {
                load(null);
            } else {
                // Opens the folder or playlist, then the knob moves through its tracks.
                nudge(openFolderControl, 1);
                mixxxTracks = true;
            }
            return;
        }
        const row = level?.rows[currentIndex];
        if (!row) {
            return;
        }
        switch (row.kind) {
        case "stick":
            if (sticks.rootOf(row.player)) {
                enter(stickLevel(row.player));
            } else {
                say("No USB stick for player " + row.player + ".");
            }
            break;
        case "mixxx":
            enter(makeLevel("mixxx", "Mixxx library", "", 0));
            break;
        case "all":
            enter(makeLevel("all", "All tracks", level.root, 0));
            break;
        case "folder":
        case "playlist":
            enter(makeLevel(row.kind, row.label, level.root, row.id));
            break;
        case "files":
            enter(makeLevel("files", row.label, level.root, 0, row.url));
            break;
        case "track":
        case "file":
            load(row);
            break;
        }
    }
    function back() {
        if (inMixxx && mixxxTracks) {
            mixxxTracks = false;
        } else if (levels.length > 1) {
            const previous = levels.slice(0, -1);
            const back = previous[previous.length - 1];
            if (back.kind === "files") {
                listFiles(back.url);
            }
            show(previous, back.index);
        } else {
            closeRequested();
        }
    }
    // A row from a stick, or with null the track selected in Mixxx's library.
    function load(row) {
        if (playControl.value > 0) {
            say("Deck " + DeckColors.number(group) + " is playing. Stop it to load a track.");
            return;
        }
        if (row) {
            player.loadTrackFromLocationUrl(row.url);
        } else {
            nudge(loadSelectedControl, 1);
        }
    }
    function nudge(control, value) {
        control.value = value;
        // Buttons have to be let go, and the knobs count each change.
        control.value = 0;
    }

    color: "#0b0b0d"

    Mixxx.ControlProxy {
        id: playControl

        group: root.group
        key: "play"
    }
    // Mixxx's library
    Mixxx.ControlProxy { id: selectTrackControl; group: "[Playlist]"; key: "SelectTrackKnob" }
    Mixxx.ControlProxy { id: selectFolderControl; group: "[Playlist]"; key: "SelectPlaylist" }
    Mixxx.ControlProxy { id: openFolderControl; group: "[Playlist]"; key: "ToggleSelectedSidebarItem" }
    Mixxx.ControlProxy { id: loadSelectedControl; group: root.group; key: "LoadSelectedTrack" }
    Connections {
        // Show what was read from a stick, and keep the place in the list.
        function onLibraryRead(stickRoot) {
            if (!root.levels.some(item => item.root === stickRoot)) {
                return;
            }
            root.levels = root.levels.map(item => {
                if (item.root !== stickRoot && item.kind !== "sources") {
                    return item;
                }
                const updated = Object.assign({}, item);
                updated.rows = root.rowsOf(updated);
                return updated;
            });
            root.currentIndex = Math.max(0, Math.min(root.currentIndex, root.level.rows.length - 1));
        }
        function onRootsChanged() {
            // Sticks came or went: the sources say so, and a level of a stick
            // that went is left.
            const present = [root.sticks.rootOf(1), root.sticks.rootOf(2)];
            const keep = root.levels.findIndex(item => item.root && !present.includes(item.root));
            const levels = (keep < 0 ? root.levels : root.levels.slice(0, keep)).map(item => {
                if (item.kind !== "sources") {
                    return item;
                }
                const updated = Object.assign({}, item);
                updated.rows = root.rowsOf(updated);
                return updated;
            });
            if (keep >= 0) {
                root.say("The USB stick was taken out.");
            }
            root.show(levels.length > 0 ? levels : [root.sourcesLevel()], keep >= 0 ? 0 : root.currentIndex);
        }

        target: root.sticks
    }
    Loader {
        id: fileLister
    }
    Connections {
        function onEntriesChanged() {
            if (root.level?.kind === "files") {
                // A new object, so that the list sees the change
                const updated = Object.assign({}, root.level);
                updated.rows = root.rowsOf(updated);
                root.levels = root.levels.slice(0, -1).concat([updated]);
                root.currentIndex = Math.max(0, Math.min(root.currentIndex, root.level.rows.length - 1));
            }
        }

        ignoreUnknownSignals: true
        target: fileLister.item
    }
    Timer {
        id: messageTimer

        interval: 3000

        onTriggered: root.message = ""
    }

    // Where the browser is
    Rectangle {
        id: pathBar

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        color: "#17171b"
        height: 46 * root.unit

        Label {
            anchors.fill: parent
            anchors.leftMargin: 14 * root.unit
            anchors.rightMargin: 14 * root.unit
            elide: Text.ElideLeft
            font.bold: true
            font.pixelSize: 19 * root.unit
            text: root.levels.map(item => item.title).join("  \u203a  ")
        }
    }

    // Touching a detail puts the songs in its order.
    Row {
        id: orderBar

        readonly property bool shown: !root.inMixxx && (root.level?.rows.some(row => row.kind === "track") ?? false)

        anchors.left: parent.left
        anchors.margins: 6 * root.unit
        anchors.right: parent.right
        anchors.top: pathBar.bottom
        height: shown ? 40 * root.unit : 0
        spacing: 6 * root.unit
        visible: shown

        Repeater {
            id: orders

            model: [
                { role: "title", label: "Title" },
                { role: "artist", label: "Artist" },
                { role: "genre", label: "Genre" },
                { role: "bpm", label: "BPM" },
                { role: "key", label: "Key" },
                { role: "seconds", label: "Time" }
            ]

            PanelButton {
                required property var modelData
                readonly property var order: root.level?.order ?? null

                height: orderBar.height
                highlighted: order?.role === modelData.role
                text: modelData.label + (highlighted ? (order.descending ? " \u25bc" : " \u25b2") : "")
                unit: root.unit
                width: (orderBar.width - (orders.count - 1) * orderBar.spacing) / orders.count

                onClicked: root.sortBy(modelData.role)
            }
        }
    }
    ListView {
        id: list

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: orderBar.shown ? orderBar.bottom : pathBar.bottom
        anchors.topMargin: orderBar.shown ? 6 * root.unit : 0
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        currentIndex: root.currentIndex
        highlightMoveDuration: 0
        model: root.inMixxx ? [] : (root.level?.rows ?? [])
        visible: !root.inMixxx

        delegate: Rectangle {
            id: row

            required property int index
            required property var modelData
            readonly property bool current: index === root.currentIndex
            readonly property bool isTrack: modelData.kind === "track" || modelData.kind === "file"

            color: current ? "#2a2a33" : index % 2 ? "#101014" : "#0b0b0d"
            height: 54 * root.unit
            width: ListView.view.width

            Rectangle {
                color: root.stickPlayer(root.level?.root ?? "") === 2 ? DeckColors.forGroup("[Channel2]") : DeckColors.forGroup("[Channel1]")
                height: parent.height
                visible: row.current
                width: 5 * root.unit
            }
            Column {
                anchors.left: parent.left
                anchors.leftMargin: 18 * root.unit
                anchors.right: numbers.left
                anchors.rightMargin: 12 * root.unit
                anchors.verticalCenter: parent.verticalCenter

                Label {
                    font.bold: true
                    font.pixelSize: 20 * root.unit
                    text: row.modelData.label
                    width: parent.width
                }
                Label {
                    color: "#9a9aa2"
                    font.pixelSize: 15 * root.unit
                    text: row.modelData.detail ?? ""
                    visible: text !== ""
                    width: parent.width
                }
            }
            Column {
                id: numbers

                anchors.right: parent.right
                anchors.rightMargin: 16 * root.unit
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(facts.implicitWidth, Math.min(genre.implicitWidth, 200 * root.unit))

                Label {
                    id: facts

                    color: "#d0d0d6"
                    font.pixelSize: 18 * root.unit
                    horizontalAlignment: Text.AlignRight
                    text: row.isTrack ? [row.modelData.bpm > 0 ? row.modelData.bpm.toFixed(1) : "", row.modelData.key ?? "", row.modelData.seconds > 0 ? DeckColors.time(row.modelData.seconds) : ""].filter(part => part).join("    ") : "\u203a"
                    width: parent.width
                }
                Label {
                    id: genre

                    color: "#9a9aa2"
                    font.pixelSize: 15 * root.unit
                    horizontalAlignment: Text.AlignRight
                    text: row.modelData.genre ?? ""
                    visible: text !== ""
                    width: parent.width
                }
            }
            MouseArea {
                anchors.fill: parent

                // A touch picks a row, a second touch opens or loads it.
                onClicked: {
                    if (row.current) {
                        root.push();
                    } else {
                        root.currentIndex = row.index;
                    }
                }
            }
        }

        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
    }
    Label {
        anchors.centerIn: list
        color: "#8a8a90"
        font.pixelSize: 20 * root.unit
        text: root.level?.kind === "stick" && !root.libraryOf(root.level.root) ? "Reading the USB stick" : "Nothing here"
        visible: !root.inMixxx && (root.level?.rows.length ?? 0) === 0
    }

    // Mixxx's own library. It can only exist once, so only while it is shown.
    Item {
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: pathBar.bottom
        visible: root.inMixxx

        Row {
            id: modes

            anchors.left: parent.left
            anchors.margins: 8 * root.unit
            anchors.top: parent.top
            spacing: 8 * root.unit

            Repeater {
                model: ["Folders", "Tracks"]

                PanelButton {
                    required property int index
                    required property string modelData

                    height: 36 * root.unit
                    highlighted: root.mixxxTracks === (index === 1)
                    text: modelData
                    unit: root.unit
                    width: 120 * root.unit

                    onClicked: root.mixxxTracks = index === 1
                }
            }
        }
        Label {
            anchors.left: modes.right
            anchors.leftMargin: 14 * root.unit
            anchors.right: parent.right
            anchors.verticalCenter: modes.verticalCenter
            color: "#8a8a90"
            font.pixelSize: 15 * root.unit
            text: "The knob moves through the " + (root.mixxxTracks ? "tracks. Push it to load." : "folders. Push it to open one.")
        }
        Loader {
            active: root.inMixxx && root.visible
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: modes.bottom
            anchors.topMargin: 8 * root.unit

            sourceComponent: Mixxx.LegacyLibraryItem {}
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12 * root.unit
        anchors.horizontalCenter: parent.horizontalCenter
        color: "#e6ff5a4f"
        height: messageLabel.implicitHeight + 20 * root.unit
        radius: 6 * root.unit
        visible: root.message !== ""
        width: Math.min(parent.width - 40 * root.unit, messageLabel.implicitWidth + 40 * root.unit)

        Label {
            id: messageLabel

            anchors.centerIn: parent
            color: "#0b0b0d"
            font.bold: true
            font.pixelSize: 18 * root.unit
            text: root.message
        }
    }

    Component.onCompleted: show([sourcesLevel()], 0)
}
