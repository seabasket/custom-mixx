// Additions to Mixxx's own Pioneer DDJ-FLX4 mapping for the DualScreen skin.
// The FLX4 has two decks, so each screen keeps showing one deck.
var DualScreenFLX4 = {};

DualScreenFLX4.init = function() {
    engine.setValue("[Skin]", "dual_two_decks", 1);
    // Turning the BROWSE knob opens the library. Scrolling itself is in the XML.
    midi.makeInputHandler(0xB6, 0x40, () => DualScreen.openLibrary());
};

DualScreenFLX4.shutdown = function() {
    engine.setValue("[Skin]", "dual_two_decks", 0);
};
