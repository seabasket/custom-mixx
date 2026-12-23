// Additions to Mixxx's own Pioneer DDJ-FLX4 mapping for the DualScreen skin.
// Mixxx's script is loaded first. The functions that this file replaces in it
// have faults there: see each comment.
// The FLX4 has two decks, so each screen keeps showing one deck.
var DualScreenFLX4 = {};

DualScreenFLX4.padModeNotes = [0x1B, 0x1E, 0x20, 0x22, 0x69, 0x6B, 0x6D, 0x6F];

// Mixxx's version tests "loop_enabled" === 0 inside the call, so it lets loop
// adjust start without a loop, and the jog wheel then stops scratching.
DualScreenFLX4.toggleLoopAdjust = function(channel, value, group, chosen, other) {
    if (value === 0 || engine.getValue(group, "loop_enabled") === 0) {
        return;
    }
    chosen[channel] = !chosen[channel];
    other[channel] = false;
};

PioneerDDJFLX4.toggleLoopAdjustIn = function(channel, _control, value, _status, group) {
    DualScreenFLX4.toggleLoopAdjust(channel, value, group, PioneerDDJFLX4.loopAdjustIn, PioneerDDJFLX4.loopAdjustOut);
};

PioneerDDJFLX4.toggleLoopAdjustOut = function(channel, _control, value, _status, group) {
    DualScreenFLX4.toggleLoopAdjust(channel, value, group, PioneerDDJFLX4.loopAdjustOut, PioneerDDJFLX4.loopAdjustIn);
};

// Mixxx's version ignores the release during loop adjust, which can leave the
// deck stuck scratching.
DualScreenFLX4.originalJogTouch = PioneerDDJFLX4.jogTouch;
PioneerDDJFLX4.jogTouch = function(channel, control, value, status, group) {
    if (value === 0) {
        engine.scratchDisable(channel + 1);
    } else {
        DualScreenFLX4.originalJogTouch.call(PioneerDDJFLX4, channel, control, value, status, group);
    }
};

// Mixxx's version lights the new pad mode but leaves the old one lit.
PioneerDDJFLX4.padModeKeyPressed = function(_channel, control, value, status) {
    if (value > 0) {
        DualScreenFLX4.padModeNotes.forEach((note) => midi.sendShortMsg(status, note, note === control ? 0x7F : 0x00));
    }
};

// In Mixxx's version a tap lines the beats up once and leaves sync off.
PioneerDDJFLX4.syncPressed = function(_channel, _control, value, _status, group) {
    if (value > 0) {
        DualScreen.toggleSync(group);
    }
};

// Holding BEAT SYNC makes the deck the master. Mixxx's version only turns sync on.
PioneerDDJFLX4.syncLongPressed = function(_channel, _control, value, _status, group) {
    if (value > 0) {
        engine.setValue(group, "sync_leader", 1);
    }
};

DualScreenFLX4.lightBeatjumpPads = function(on) {
    [0x97, 0x98, 0x99, 0x9A].forEach((status) => {
        for (let pad = 0; pad < 8; pad++) {
            midi.sendShortMsg(status, 0x20 + pad, on ? 0x7F : 0x00);
        }
    });
};

DualScreenFLX4.init = function() {
    engine.setValue("[Skin]", "dual_two_decks", 1);
    DualScreen.watchDecks();
    // Turning the BROWSE knob opens the library. Scrolling itself is in the XML.
    midi.makeInputHandler(0xB6, 0x40, () => DualScreen.openLibrary());
    DualScreenFLX4.lightBeatjumpPads(true);

    // Ask for the position of every knob and fader. Soft takeover would drop
    // the tempo sliders' answer, so it starts after the answers are in.
    const decks = ["[Channel1]", "[Channel2]"];
    decks.forEach((group) => engine.softTakeover(group, "rate", false));
    midi.sendSysexMsg([0xF0, 0x00, 0x40, 0x05, 0x00, 0x00, 0x04, 0x05, 0x00, 0x03, 0x01, 0xF7], 12);
    engine.beginTimer(1000, () => decks.forEach((group) => engine.softTakeover(group, "rate", true)), true);
};

DualScreenFLX4.shutdown = function() {
    DualScreenFLX4.lightBeatjumpPads(false);
    engine.setValue("[Skin]", "dual_two_decks", 0);
};
