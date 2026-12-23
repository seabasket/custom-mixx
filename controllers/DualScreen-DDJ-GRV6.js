// Additions to the Pioneer DDJ-GRV6 mapping for the DualScreen skin:
// deck select, library browsing, hot cue pads and beat jump pads on 4 decks.
//
// From AlphaTheta's "DDJ-GRV6 MIDI message list E1":
//   deck on/off: note 0x3C on 0x90-0x93
//   pads: 0x97/0x99/0x9B/0x9D for decks 1-4, plus one with SHIFT
// The pad note numbers (hot cue 0x00-0x07, beat jump 0x20-0x27) follow other
// Pioneer DJ controllers and are not yet confirmed on a GRV6.

var DualScreenGRV6 = {};

DualScreenGRV6.deckOnNote = 0x3C;
DualScreenGRV6.hotcueNote = 0x00;
DualScreenGRV6.beatjumpNote = 0x20;
// Pads 1-8, in beats. Negative jumps back.
DualScreenGRV6.beatjumps = [-1, 1, -2, 2, -4, 4, -8, 8];
DualScreenGRV6.connections = [];

DualScreenGRV6.selectDeck = function(deck) {
    const side = (deck - 1) % 2;
    engine.setValue("[Skin]", side === 0 ? "dual_left_layer" : "dual_right_layer", deck > 2 ? 1 : 0);
};

DualScreenGRV6.initDeck = function(deck) {
    const group = `[Channel${deck}]`;
    const padStatus = 0x97 + (deck - 1) * 2;

    midi.makeInputHandler(0x90 + deck - 1, DualScreenGRV6.deckOnNote, (_channel, _control, value) => {
        if (value > 0) {
            DualScreenGRV6.selectDeck(deck);
        }
    });

    for (let pad = 0; pad < 8; pad++) {
        const hotcue = `hotcue_${pad + 1}`;
        const note = DualScreenGRV6.hotcueNote + pad;
        midi.makeInputHandler(padStatus, note, (_channel, _control, value) => {
            engine.setValue(group, `${hotcue}_activate`, value > 0 ? 1 : 0);
        });
        midi.makeInputHandler(padStatus + 1, note, (_channel, _control, value) => {
            engine.setValue(group, `${hotcue}_clear`, value > 0 ? 1 : 0);
        });
        const connection = engine.makeConnection(group, `${hotcue}_status`, (value) => {
            midi.sendShortMsg(padStatus, note, value > 0 ? 0x7F : 0x00);
            midi.sendShortMsg(padStatus + 1, note, value > 0 ? 0x7F : 0x00);
        });
        if (connection) {
            DualScreenGRV6.connections.push(connection);
            connection.trigger();
        }

        const beats = DualScreenGRV6.beatjumps[pad];
        const jump = `beatjump_${Math.abs(beats)}_${beats < 0 ? "backward" : "forward"}`;
        midi.makeInputHandler(padStatus, DualScreenGRV6.beatjumpNote + pad, (_channel, _control, value) => {
            engine.setValue(group, jump, value > 0 ? 1 : 0);
        });
    }
};

DualScreenGRV6.init = function() {
    engine.setValue("[Skin]", "dual_two_decks", 0);
    if (engine.getValue("[App]", "num_decks") < 4) {
        engine.setValue("[App]", "num_decks", 4);
    }
    for (let deck = 1; deck <= 4; deck++) {
        DualScreenGRV6.initDeck(deck);
    }
    // Turning the BROWSE knob opens the library. Scrolling itself is in the XML.
    midi.makeInputHandler(0xB6, 0x40, () => DualScreen.openLibrary());
};

DualScreenGRV6.shutdown = function() {
    DualScreenGRV6.connections.forEach((connection) => connection.disconnect());
    DualScreenGRV6.connections = [];
};
