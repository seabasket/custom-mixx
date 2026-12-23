// Runs the GRV6 mapping script against a stand-in for Mixxx: node tests/grv6-mapping.test.js
const assert = require("node:assert");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const values = {};
const handlers = {};
const sent = [];
const calls = [];
let scratching = 0;
const context = {
    engine: {
        getValue: (group, key) => values[group + key] || 0,
        setValue: (group, key, value) => { values[group + key] = value; },
        makeConnection: (group, key, callback) => ({
            trigger: () => callback(values[group + key] || 0),
            disconnect: () => {},
        }),
        softTakeover: () => {},
        scratchEnable: (deck, steps) => { scratching = deck; calls.push(["enable", deck, steps]); },
        scratchDisable: (deck) => { scratching = 0; calls.push(["disable", deck]); },
        scratchTick: (deck, ticks) => calls.push(["tick", deck, ticks]),
        isScratching: (deck) => scratching === deck,
    },
    midi: {
        makeInputHandler: (status, number, callback) => {
            const key = `${status},${number}`;
            assert(!handlers[key], `two handlers for ${key}`);
            handlers[key] = callback;
        },
        sendShortMsg: (...bytes) => sent.push(bytes),
    },
};
vm.createContext(context);
const folder = path.join(__dirname, "..", "controllers");
const source = ["DualScreen-common.js", "DualScreen-DDJ-GRV6.js"]
    .map((name) => fs.readFileSync(path.join(folder, name), "utf8")).join("\n");
vm.runInContext(source, context);
context.DualScreenGRV6.init();
const send = (status, number, value) => handlers[`${status},${number}`](status & 15, number, value, status);
const wasSent = (...bytes) => sent.some((message) => message.join() === bytes.join());

assert.equal(values["[App]num_decks"], 4);
assert(wasSent(0x9D, 0x27, 0x7F), "beat jump pads are lit");

// Deck select
send(0x92, 0x3C, 127);
assert.equal(values["[Skin]dual_left_layer"], 1);
send(0x92, 0x3C, 0);
send(0x90, 0x3C, 127);
assert.equal(values["[Skin]dual_left_layer"], 0);
send(0x93, 0x3C, 127);
assert.equal(values["[Skin]dual_right_layer"], 1);

// Pads
send(0x9D, 7, 127);
assert.equal(values["[Channel4]hotcue_8_activate"], 1);
send(0x9B, 0x24, 127);
assert.equal(values["[Channel3]beatjump_4_backward"], 1);
send(0x98, 0, 127);
assert.equal(values["[Channel1]hotcue_1_clear"], 1);
send(0x97, 0x62, 127);
assert.equal(values["[Channel1]beatloop_1_toggle"], 1);

// Jog
send(0x90, 0x36, 127);
send(0xB0, 0x22, 0x30);
assert.deepEqual(calls.splice(0), [["enable", 1, 7200], ["tick", 1, -16]]);

// Switching deck while holding the platter and a hot cue lets go of both
send(0x97, 2, 127);
send(0x90, 0x3C, 0);
assert.deepEqual(calls.splice(0), [["disable", 1]]);
assert.equal(values["[Channel1]hotcue_3_activate"], 0);

// Tempo: middle is no change, with and without SHIFT
send(0xB1, 0x00, 0x40);
send(0xB1, 0x20, 0);
assert.equal(values["[Channel2]rate"], 0);
send(0xB1, 0x05, 0);
send(0xB1, 0x25, 0);
assert.equal(values["[Channel2]rate"], 1);

// Beat sync: a press turns it on for the deck and the master, the next turns it off
values["[Channel1]play"] = 1;
values["[Channel2]play"] = 1;
context.DualScreen.playingSince = { "[Channel1]": 200, "[Channel2]": 100, "[Channel3]": 0, "[Channel4]": 0 };
send(0x90, 0x58, 127);
send(0x90, 0x58, 0);
assert.equal(values["[Channel2]sync_leader"], 1);
assert.equal(values["[Channel1]sync_enabled"], 1);
send(0x90, 0x58, 127);
assert.equal(values["[Channel1]sync_enabled"], 0);
send(0x91, 0x58, 127);
assert(!values["[Channel2]sync_enabled"], "the master does not follow another deck");
values["[Channel2]play"] = 0;

// Library: opens over the side that is not playing, VIEW closes it
values["[Channel1]play"] = 1;
send(0xB6, 0x40, 1);
assert.equal(values["[Skin]dual_browse_right"], 1);
send(0x96, 0x7A, 127);
assert.equal(values["[Skin]dual_browse_right"], 0);

// No code is both in the XML and in the script, except BROWSE, which is meant to be
const xml = fs.readFileSync(path.join(folder, "DualScreen-DDJ-GRV6.midi.xml"), "utf8");
const inputs = [...xml.split("<outputs>")[0].matchAll(/<status>(\w+)<\/status>\s*<midino>(\w+)</g)]
    .map(([, status, number]) => `${Number(status)},${Number(number)}`);
assert.equal(new Set(inputs).size, inputs.length, "a code is in the XML twice");
assert.deepEqual(inputs.filter((key) => handlers[key]), [`${0xB6},${0x40}`]);

sent.forEach((bytes) => assert(bytes.slice(1).every((byte) => byte >= 0 && byte <= 0x7F), `bad MIDI ${bytes}`));
context.DualScreenGRV6.shutdown();
console.log("GRV6 mapping: ok");
