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
