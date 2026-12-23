// DDJ-GRV6 mapping for the DualScreen skin: the parts that need logic.
// Plain buttons, knobs and faders are in the XML, which
// tools/make_grv6_mapping.py writes.
//
// The controller switches decks itself: with DECK 3 selected, the left side
// sends deck 3's codes. Only the screens have to be told.

var DualScreenGRV6 = {};

// Messages for one full turn of the jog wheel. Not measured on a GRV6 yet:
// other projects use 6473 and 7200. If scratching moves the track too far,
// raise it. If it moves too little, lower it.
DualScreenGRV6.jogStepsPerTurn = 7200;
DualScreenGRV6.scratchAlpha = 1 / 8;
DualScreenGRV6.scratchBeta = DualScreenGRV6.scratchAlpha / 32;
// How far one jog message nudges a playing deck, and seeks with SHIFT.
DualScreenGRV6.nudgeScale = 0.08;
DualScreenGRV6.seekScale = 15;

DualScreenGRV6.tempoRanges = [0.06, 0.10, 0.16, 0.50];
// Pads 1-8, in beats. Negative jumps back.
DualScreenGRV6.beatjumps = [-1, 1, -2, 2, -4, 4, -8, 8];
DualScreenGRV6.beatloops = ["0.25", "0.5", "1", "2", "4", "8", "16", "32"];

DualScreenGRV6.connections = [];

DualScreenGRV6.connect = function(group, key, callback) {
    const connection = engine.makeConnection(group, key, callback);
    if (connection) {
        DualScreenGRV6.connections.push(connection);
        connection.trigger();
    }
};

DualScreenGRV6.initJog = function(deck, group) {
    const notes = 0x90 + deck - 1;
    const knobs = 0xB0 + deck - 1;
    const nudge = (value) => engine.setValue(group, "jog", (value - 0x40) * DualScreenGRV6.nudgeScale);
    const seek = (_channel, _control, value) => {
        engine.setValue(group, "jog", (value - 0x40) * DualScreenGRV6.seekScale);
    };

    midi.makeInputHandler(notes, 0x36, (_channel, _control, value) => {
        if (value > 0) {
            engine.scratchEnable(deck, DualScreenGRV6.jogStepsPerTurn, 33 + 1 / 3,
                DualScreenGRV6.scratchAlpha, DualScreenGRV6.scratchBeta);
        } else {
            engine.scratchDisable(deck);
        }
    });
    // Platter in vinyl mode
    midi.makeInputHandler(knobs, 0x22, (_channel, _control, value) => {
        if (engine.isScratching(deck)) {
            engine.scratchTick(deck, value - 0x40);
        } else {
            nudge(value);
        }
    });
    // Platter with vinyl mode off
    midi.makeInputHandler(knobs, 0x23, (_channel, _control, value) => {
        if (engine.isScratching(deck)) {
            engine.scratchDisable(deck);
        }
        nudge(value);
    });
    // Side of the wheel
    midi.makeInputHandler(knobs, 0x21, (_channel, _control, value) => nudge(value));
    // With SHIFT: platter and side
    midi.makeInputHandler(knobs, 0x29, seek);
    midi.makeInputHandler(knobs, 0x26, seek);

    // Light that turns with the record, 0x00-0x48
    let lastPosition = -1;
    DualScreenGRV6.connect(group, "playposition", (value) => {
        const turns = value * engine.getValue(group, "duration") * (33 + 1 / 3) / 60;
        const position = turns > 0 ? Math.floor((turns % 1) * 0x48) : 0;
        if (position !== lastPosition) {
            lastPosition = position;
            midi.sendShortMsg(0xBF, deck - 1, position);
        }
    });
};

DualScreenGRV6.initTempo = function(deck, group) {
    const knobs = 0xB0 + deck - 1;
    let high = 0;
    // Decks 1 and 3 share a slider, and so do 2 and 4: after switching, a deck
    // keeps its tempo until the slider passes it.
    engine.softTakeover(group, "rate", true);
    // The slider uses other codes while SHIFT is held.
    [0x00, 0x05].forEach((control) => {
        midi.makeInputHandler(knobs, control, (_channel, _control, value) => {
            high = value;
        });
        midi.makeInputHandler(knobs, control + 0x20, (_channel, _control, value) => {
            engine.setValue(group, "rate", 1 - ((high << 7) + value) / 0x2000);
        });
    });
    // SHIFT + MASTER TEMPO: next tempo range
    midi.makeInputHandler(0x90 + deck - 1, 0x60, (_channel, _control, value) => {
        if (value === 0) {
            return;
        }
        const current = engine.getValue(group, "rateRange");
        const next = DualScreenGRV6.tempoRanges.find((range) => range > current + 0.001);
        engine.setValue(group, "rateRange", next || DualScreenGRV6.tempoRanges[0]);
    });
};

DualScreenGRV6.initPads = function(deck, group) {
    const status = 0x97 + (deck - 1) * 2;
    const heldHotcues = new Set();
    // The lights are separate for each SHIFT state.
    const light = (note, on) => {
        midi.sendShortMsg(status, note, on ? 0x7F : 0x00);
        midi.sendShortMsg(status + 1, note, on ? 0x7F : 0x00);
    };

    for (let pad = 0; pad < 8; pad++) {
        const hotcue = `hotcue_${pad + 1}`;
        midi.makeInputHandler(status, pad, (_channel, _control, value) => {
            if (value > 0) {
                heldHotcues.add(hotcue);
            } else {
                heldHotcues.delete(hotcue);
            }
            engine.setValue(group, `${hotcue}_activate`, value > 0 ? 1 : 0);
        });
        midi.makeInputHandler(status + 1, pad, (_channel, _control, value) => {
            engine.setValue(group, `${hotcue}_clear`, value > 0 ? 1 : 0);
        });
        DualScreenGRV6.connect(group, `${hotcue}_status`, (value) => light(pad, value > 0));

        const beats = DualScreenGRV6.beatjumps[pad];
        const jump = `beatjump_${Math.abs(beats)}_${beats < 0 ? "backward" : "forward"}`;
        midi.makeInputHandler(status, 0x20 + pad, (_channel, _control, value) => {
            engine.setValue(group, jump, value > 0 ? 1 : 0);
        });
        light(0x20 + pad, true);

        const size = DualScreenGRV6.beatloops[pad];
        midi.makeInputHandler(status, 0x60 + pad, (_channel, _control, value) => {
            if (value > 0) {
                engine.setValue(group, `beatloop_${size}_toggle`, 1);
            }
        });
        DualScreenGRV6.connect(group, `beatloop_${size}_enabled`, (value) => light(0x60 + pad, value > 0));
    }

    // Deck select: 0x7F when this deck gets the controls, 0x00 when it loses them.
    midi.makeInputHandler(0x90 + deck - 1, 0x3C, (_channel, _control, value) => {
        if (value > 0) {
            engine.setValue("[Skin]", deck % 2 === 1 ? "dual_left_layer" : "dual_right_layer", deck > 2 ? 1 : 0);
            return;
        }
        // Whatever is still held will be let go on the other deck's codes.
        if (engine.isScratching(deck)) {
            engine.scratchDisable(deck);
        }
        heldHotcues.forEach((hotcue) => engine.setValue(group, `${hotcue}_activate`, 0));
        heldHotcues.clear();
        engine.setValue(group, "cue_default", 0);
    });
};

DualScreenGRV6.init = function() {
    engine.setValue("[Skin]", "dual_two_decks", 0);
    if (engine.getValue("[App]", "num_decks") < 4) {
        engine.setValue("[App]", "num_decks", 4);
    }
    DualScreen.watchDecks();
    for (let deck = 1; deck <= 4; deck++) {
        const group = `[Channel${deck}]`;
        midi.makeInputHandler(0x90 + deck - 1, 0x58, (_channel, _control, value) => {
            if (value > 0) {
                DualScreen.toggleSync(group);
            }
        });
        DualScreenGRV6.initJog(deck, group);
        DualScreenGRV6.initTempo(deck, group);
        DualScreenGRV6.initPads(deck, group);
        DualScreenGRV6.connect(group, "vu_meter", (value) => {
            midi.sendShortMsg(0xB0 + deck - 1, 0x02, Math.min(0x7F, Math.round(value * 0x7F)));
        });
    }
    // Turning BROWSE opens the library. Scrolling itself is in the XML.
    midi.makeInputHandler(0xB6, 0x40, () => DualScreen.openLibrary());
    // VIEW opens and closes it.
    midi.makeInputHandler(0x96, 0x7A, (_channel, _control, value) => {
        if (value > 0) {
            DualScreen.toggleLibrary();
        }
    });
};

DualScreenGRV6.shutdown = function() {
    DualScreenGRV6.connections.forEach((connection) => connection.disconnect());
    DualScreenGRV6.connections = [];
    for (let deck = 0; deck < 4; deck++) {
        midi.sendShortMsg(0xB0 + deck, 0x02, 0x00);
        [0x00, 0x20, 0x60].forEach((mode) => {
            for (let pad = 0; pad < 8; pad++) {
                midi.sendShortMsg(0x97 + deck * 2, mode + pad, 0x00);
                midi.sendShortMsg(0x98 + deck * 2, mode + pad, 0x00);
            }
        });
    }
};
