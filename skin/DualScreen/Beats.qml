import QtQml
import QtQml.WorkerScript
import QtQuick

// The beats of all decks, and which deck is the master.
Item {
    id: root

    readonly property var groups: ["[Channel1]", "[Channel2]", "[Channel3]", "[Channel4]"]
    readonly property bool ready: decks.count === groups.length
    property DeckBeats master: ready ? deck(groups[0]) : null

    // A deck started, stopped, loaded or took the lead.
    signal deckChanged

    function deck(group) {
        return ready ? decks.objectAt(groups.indexOf(group)) : null;
    }
    // The playing deck that leads sync, or else the one that has been playing
    // longest, as on Pioneer DJ players. Null if none is playing.
    function masterOf(someGroups) {
        const playing = someGroups.map(deck).filter(deck => deck.playing);
        return playing.find(deck => deck.leading) ?? playing.sort((a, b) => a.playingSince - b.playingSince)[0] ?? null;
    }
    function chooseMaster() {
        if (ready) {
            // While everything is stopped, the last master stays.
            master = masterOf(groups) ?? (master.loaded ? master : groups.map(deck).find(deck => deck.loaded)) ?? master;
        }
    }

    visible: false

    onDeckChanged: chooseMaster()

    Instantiator {
        id: decks

        model: root.groups

        delegate: DeckBeats {
            id: deckBeats

            required property string modelData

            group: modelData

            // Several decks can change at once, for example when the lead moves.
            onDeckChanged: Qt.callLater(root.deckChanged)
            onTrackUrlChanged: {
                rekordbox = { times: [], numbers: [], url: "", shift: 0, key: "" };
                Qt.callLater(readBeats);
                if (trackUrl) {
                    worker.sendMessage({ group: group, url: trackUrl, mac: Qt.platform.os === "osx" || Qt.platform.os === "macos" });
                }
            }
        }
    }
    WorkerScript {
        id: worker

        source: "rekordboxWorker.mjs"

        onMessage: message => {
            const deck = root.deck(message.group);
            if (message.url === deck?.trackUrl) {
                deck.rekordbox = message;
                deck.countBars();
            }
        }
    }
}
