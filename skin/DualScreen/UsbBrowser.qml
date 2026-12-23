import Mixxx 1.0 as Mixxx
import QtQml
import QtQuick

// The rekordbox and Serato playlists on the USB sticks, and where the user is
// in them. Both screens share one of these, so the place stays when the library
// closes. It also answers the BROWSE and LOAD buttons of the controller.
Item {
    id: root

    readonly property var playlists: usbLibrary.playlists
    readonly property var tracks: usbLibrary.tracks
    readonly property string openedKey: usbLibrary.openedKey
    readonly property string reading: usbLibrary.reading
    readonly property var unreadable: usbLibrary.unreadable
    readonly property var unsupported: usbLibrary.unsupported

    property int playlistRow: -1
    property int trackRow: -1
    // Whether BROWSE moves through the songs or through the playlists.
    property bool inTracks: false
    property var openFolders: ({})
    property string sortRole: "position"
    property bool sortDescending: false
    // Why a song did not load, for a few seconds.
    property string message: ""

    readonly property var playlist: playlists[playlistRow] ?? null
    readonly property int trackCount: tracks.count
    readonly property var parents: findParents(playlists)
    readonly property bool shown: leftControl.value > 0 || rightControl.value > 0

    // The knob was pressed on a song. The screen that shows the library knows for
    // which deck that is.
    signal loadPressed

    // For each playlist, the row of the folder it is in, or -1.
    function findParents(list) {
        const open = [];
        return list.map((entry, row) => {
            open.length = entry.depth;
            const parent = open[entry.depth - 1] ?? -1;
            open.push(row);
            return parent;
        });
    }
    function isVisible(row, folders) {
        for (let parent = parents[row] ?? -1; parent >= 0; parent = parents[parent]) {
            if (!folders[playlists[parent].key]) {
                return false;
            }
        }
        return true;
    }
    function toggleFolder(row) {
        const key = playlists[row].key;
        openFolders = Object.assign({}, openFolders, { [key]: !openFolders[key] });
    }
    function selectPlaylist(row) {
        inTracks = false;
        playlistRow = row;
        openTimer.restart();
    }
    function openPlaylist() {
        openTimer.stop();
        if (playlist && playlist.key !== openedKey) {
            sortRole = "position";
            sortDescending = false;
            usbLibrary.open(playlist.key);
            trackRow = trackCount > 0 ? 0 : -1;
        }
    }
    function sortBy(role) {
        // A second touch turns the order around, a third brings the playlist's
        // own order back.
        if (sortRole !== role) {
            sortRole = role;
            sortDescending = false;
        } else if (!sortDescending) {
            sortDescending = true;
        } else {
            sortRole = "position";
            sortDescending = false;
        }
        tracks.sortBy(sortRole, sortDescending);
        trackRow = trackCount > 0 ? 0 : -1;
    }

    function move(steps) {
        if (inTracks) {
            trackRow = Math.max(0, Math.min(trackCount - 1, trackRow + steps));
            return;
        }
        let row = playlistRow;
        for (let left = Math.abs(steps); left > 0; left--) {
            let next = row + Math.sign(steps);
            while (next in playlists && !isVisible(next, openFolders)) {
                next += Math.sign(steps);
            }
            if (!(next in playlists)) {
                break;
            }
            row = next;
        }
        if (row !== playlistRow) {
            selectPlaylist(row);
        }
    }
    // Into the selected folder or playlist.
    function enter() {
        if (!playlist) {
            return;
        }
        openPlaylist();
        const open = openFolders[playlist.key] ?? false;
        if (playlist.folder && !(open && trackCount > 0)) {
            toggleFolder(playlistRow);
        } else if (trackCount > 0) {
            inTracks = true;
        }
    }
    function back() {
        if (inTracks) {
            inTracks = false;
        } else if (playlist?.folder && openFolders[playlist.key]) {
            toggleFolder(playlistRow);
        } else if (parents[playlistRow] >= 0) {
            selectPlaylist(parents[playlistRow]);
        }
    }
    function load(group) {
        if (!inTracks || trackRow < 0) {
            return;
        }
        const deck = decks.objectAt(group.charAt(8) - 1);
        if (deck.playing) {
            say("Deck " + group.charAt(8) + " is playing. Stop it before you load another song.");
            return;
        }
        const track = tracks.getTrack(trackRow);
        if (!track) {
            say("The file of this song is not on the stick.");
            return;
        }
        deck.player.loadTrack(track);
    }
    function say(text) {
        message = text;
        messageTimer.restart();
    }

    visible: false

    onPlaylistsChanged: {
        // Stay where the user was, also when a stick came or went.
        const row = playlists.findIndex(entry => entry.key === openedKey);
        if (row >= 0) {
            playlistRow = row;
            return;
        }
        inTracks = false;
        playlistRow = playlists.length > 0 ? 0 : -1;
        trackRow = -1;
        openPlaylist();
    }

    Mixxx.UsbLibrary {
        id: usbLibrary
    }
    // Turning the knob fast should not open every playlist on the way.
    Timer {
        id: openTimer

        interval: 150

        onTriggered: root.openPlaylist()
    }
    Timer {
        id: messageTimer

        interval: 5000

        onTriggered: root.message = ""
    }
    Mixxx.ControlProxy { id: leftControl; group: "[Skin]"; key: "dual_browse_left" }
    Mixxx.ControlProxy { id: rightControl; group: "[Skin]"; key: "dual_browse_right" }

    component LibraryControl: Mixxx.ControlProxy {
        id: libraryControl

        signal used(int steps)

        group: "[Library]"

        onValueChanged: {
            if (value !== 0 && root.shown) {
                libraryControl.used(value);
            }
        }
    }
    LibraryControl { key: "MoveVertical"; onUsed: steps => root.move(steps) }
    LibraryControl { key: "ScrollVertical"; onUsed: steps => root.move(steps * 10) }
    LibraryControl { key: "MoveFocusBackward"; onUsed: root.back() }
    // The FLX4 has only this one for pressing the knob, so there it also leads
    // back to the playlists.
    LibraryControl {
        key: "MoveFocusForward"

        onUsed: root.inTracks ? root.back() : root.enter()
    }
    LibraryControl {
        key: "GoToItem"

        onUsed: {
            if (root.inTracks) {
                root.loadPressed();
            } else {
                root.enter();
            }
        }
    }
    Instantiator {
        id: decks

        model: 4

        delegate: QtObject {
            id: deck

            required property int index
            readonly property string group: "[Channel" + (index + 1) + "]"
            readonly property var player: Mixxx.PlayerManager.getPlayer(group)
            readonly property bool playing: playControl.value > 0
            readonly property Mixxx.ControlProxy playControl: Mixxx.ControlProxy { group: deck.group; key: "play" }
            readonly property Mixxx.ControlProxy loadControl: Mixxx.ControlProxy {
                group: deck.group
                key: "LoadSelectedTrack"

                onValueChanged: {
                    if (value > 0 && root.shown) {
                        root.load(deck.group);
                    }
                }
            }
        }
    }
}
