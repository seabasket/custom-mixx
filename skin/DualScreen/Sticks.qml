import QtQml
import QtQml.WorkerScript
import QtQuick

// The USB sticks with a rekordbox or Serato library, and which player each
// belongs to. A computer cannot tell which USB port a stick is in, so the first
// stick found belongs to player 1 and the next one to player 2. A stick keeps
// its player until it is taken out. With both in at the start, they go in the
// order of their names.
Item {
    id: root

    // Player 1's and player 2's stick, as file URLs, or "" for none.
    property var roots: ["", ""]
    property var formats: ({})
    // The tracks and playlists of each stick, once read
    property var libraries: ({})
    // Folders that may be sticks
    readonly property var candidates: {
        if (Qt.platform.os === "windows") {
            return "DEFGHIJKLMNOPQRSTUVWXYZ".split("").map(letter => "file:///" + letter + ":");
        }
        return (volumes.item?.urls ?? []).concat(media.item?.urls ?? []);
    }

    signal libraryRead(string stickRoot)

    function rootOf(player) {
        return roots[player - 1] ?? "";
    }
    // The name of a stick, such as RED or E:
    function nameOf(player) {
        const stickRoot = rootOf(player);
        return stickRoot ? decodeURIComponent(stickRoot.slice(stickRoot.lastIndexOf("/") + 1)) : "";
    }
    function formatOf(player) {
        return formats[rootOf(player)] ?? "";
    }
    function swap() {
        roots = [roots[1], roots[0]];
    }
    function readLibrary(stickRoot) {
        if (stickRoot) {
            const crates = crateLists.itemAt(roots.indexOf(stickRoot))?.names ?? [];
            worker.sendMessage({ kind: "library", root: stickRoot, crates: crates });
        }
    }
    function look() {
        if (candidates.length > 0) {
            worker.sendMessage({ kind: "probe", roots: candidates });
        }
    }

    visible: false

    Loader {
        id: volumes

        Component.onCompleted: {
            if (Qt.platform.os === "osx" || Qt.platform.os === "macos") {
                setSource("VolumeList.qml", { folder: "file:///Volumes" });
            }
        }
    }
    Loader {
        id: media

        Component.onCompleted: {
            if (Qt.platform.os === "linux") {
                setSource("VolumeList.qml", { folder: "file:///media" });
            }
        }
    }
    // The names of the Serato crates on each player's stick
    Repeater {
        id: crateLists

        model: 2

        Loader {
            id: crateList

            required property int index
            readonly property string stickRoot: root.roots[index]
            readonly property var names: item?.names ?? []

            // Their list can come after the stick was opened.
            onNamesChanged: {
                if (names.length > 0 && stickRoot && root.libraries[stickRoot]) {
                    root.readLibrary(stickRoot);
                }
            }
            onStickRootChanged: load()

            function load() {
                if (stickRoot && root.formats[stickRoot] === "serato") {
                    setSource("CrateList.qml", { folder: stickRoot + "/_Serato_/Subcrates" });
                } else {
                    source = "";
                }
            }
        }
    }
    Timer {
        interval: 4000
        repeat: true
        running: true
        triggeredOnStart: true

        onTriggered: root.look()
    }
    WorkerScript {
        id: worker

        source: "rekordboxWorker.mjs"

        onMessage: message => {
            if (message.kind === "probe") {
                const formats = {};
                message.found.forEach(stick => {
                    formats[stick.root] = stick.format;
                });
                root.formats = formats;
                const present = message.found.map(stick => stick.root);
                const next = root.roots.map(stickRoot => present.includes(stickRoot) ? stickRoot : "");
                for (const stickRoot of present) {
                    const free = next.indexOf("");
                    if (!next.includes(stickRoot) && free >= 0) {
                        next[free] = stickRoot;
                    }
                }
                if (next[0] !== root.roots[0] || next[1] !== root.roots[1]) {
                    root.roots = next;
                }
            } else if (message.kind === "library") {
                const libraries = Object.assign({}, root.libraries);
                libraries[message.root] = message.library;
                root.libraries = libraries;
                root.libraryRead(message.root);
            }
        }
    }
}
