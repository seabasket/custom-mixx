// Shared by the DualScreen controller mappings.
var DualScreen = {};

DualScreen.selectedDeck = function(side) {
    const layer = engine.getValue("[Skin]", side === 0 ? "dual_left_layer" : "dual_right_layer");
    return `[Channel${side + 1 + (layer > 0 ? 2 : 0)}]`;
};

DualScreen.libraryOpen = function() {
    return engine.getValue("[Skin]", "dual_browse_left") > 0 || engine.getValue("[Skin]", "dual_browse_right") > 0;
};

// Opens the library over a deck that is not playing, the left one if both or
// neither are.
DualScreen.openLibrary = function() {
    if (DualScreen.libraryOpen()) {
        return;
    }
    const leftPlays = engine.getValue(DualScreen.selectedDeck(0), "play") > 0;
    const rightPlays = engine.getValue(DualScreen.selectedDeck(1), "play") > 0;
    engine.setValue("[Skin]", leftPlays && !rightPlays ? "dual_browse_right" : "dual_browse_left", 1);
};

DualScreen.toggleLibrary = function() {
    if (DualScreen.libraryOpen()) {
        engine.setValue("[Skin]", "dual_browse_left", 0);
        engine.setValue("[Skin]", "dual_browse_right", 0);
    } else {
        DualScreen.openLibrary();
    }
};

// When each deck started playing, to tell which one is the master.
DualScreen.playingSince = {};

DualScreen.watchDecks = function() {
    for (let deck = 1; deck <= engine.getValue("[App]", "num_decks"); deck++) {
        const group = `[Channel${deck}]`;
        DualScreen.playingSince[group] = 0;
        engine.makeConnection(group, "play", (value) => {
            DualScreen.playingSince[group] = value > 0 ? Date.now() : 0;
        }).trigger();
    }
};

// The same deck that the screens show as the master (Beats.qml): the playing
// deck that leads sync, or else the one that has been playing longest.
DualScreen.master = function() {
    const since = DualScreen.playingSince;
    const playing = Object.keys(since).filter((group) => since[group] > 0);
    return playing.find((group) => engine.getValue(group, "sync_leader") > 0) ||
        playing.sort((a, b) => since[a] - since[b])[0];
};

// BEAT SYNC: on until it is pressed again, as in rekordbox. Mixxx's own button
// needs a long press to stay on. It also only holds decks together that all
// have sync on, so this turns it on for the master too.
DualScreen.toggleSync = function(group) {
    if (engine.getValue(group, "sync_enabled") > 0) {
        engine.setValue(group, "sync_enabled", 0);
        return;
    }
    const master = DualScreen.master();
    if (master) {
        engine.setValue(master, "sync_leader", 1);
    }
    if (master !== group) {
        engine.setValue(group, "sync_enabled", 1);
    }
};
