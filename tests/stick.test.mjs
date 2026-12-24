// Tests reading the browser's tracks and the cues from USB sticks: node tests/stick.test.mjs
import assert from "node:assert";
import fs from "node:fs";
import vm from "node:vm";
import { readCues, readLibrary } from "../skin/DualScreen/RekordboxGrid.mjs";
import { readSeratoLibrary } from "../skin/DualScreen/SeratoLibrary.mjs";
import { analysis, database, extendedAnalysis } from "./fake-rekordbox-stick.mjs";

const toArrayBuffer = buffer => new Uint8Array(buffer).buffer;
const load = name => {
    const context = vm.createContext({});
    vm.runInContext(fs.readFileSync(new URL(`../skin/DualScreen/${name}`, import.meta.url), "utf8").replace(".pragma library", ""), context);
    return context;
};

// The tracks and playlists, over several pages
const tracks = Array.from({ length: 30 }, (_, i) => ({
    id: i + 1, title: `Track ${String(i).padStart(2, "0")}`, artist: 1 + i % 2, key: 3, bpm: 124.5, seconds: 200 + i,
    file: `/Contents/Artist/Track ${i}.mp3`, analysis: `/PIONEER/USBANLZ/P0/${i}/ANLZ0000.DAT`
}));
tracks[0].title = "zebra";
tracks[1].title = "\u00c9t\u00e9";
tracks[2].title = "";
const library = readLibrary(toArrayBuffer(database({
    tracks: tracks,
    artists: [{ id: 1, name: "Daft Punk" }, { id: 2, name: "Beyonc\u00e9" }],
    keys: [{ id: 3, name: "8A" }],
    playlists: [
        { id: 1, parent: 0, order: 1, folder: true, name: "Sets" },
        { id: 2, parent: 1, order: 0, name: "Warm up" },
        { id: 3, parent: 0, order: 0, name: "Peak time" }
    ],
    entries: [{ index: 2, track: 5, playlist: 2 }, { index: 1, track: 9, playlist: 2 }, { index: 1, track: 1, playlist: 3 }]
}, 7)));
assert.equal(library.tracks.length, 30);
// Sorted by title, without a title the file name
assert.equal(library.tracks[0].title, "\u00c9t\u00e9");
assert.equal(library.tracks.at(-1).title, "zebra");
assert(library.tracks.some(track => track.title === "Track 2.mp3"));
const first = library.tracks.find(track => track.id === 4);
assert.deepEqual(first, { id: 4, title: "Track 03", artist: "Beyonc\u00e9", bpm: 124.5, key: "8A", path: "/Contents/Artist/Track 3.mp3", seconds: 203 });
assert.deepEqual(library.playlists.map(playlist => [playlist.name, playlist.parent, playlist.folder]), [["Warm up", 1, false], ["Peak time", 0, false], ["Sets", 0, true]]);
assert.deepEqual(library.entries[2], [9, 5]);
assert.deepEqual(library.entries[3], [1]);

// Cues: Mixxx would put the memory cues on pads, so they are kept apart.
const cues = [
    { hot: 1, time: 1.5, color: 0xff0000, comment: "Drop" },
    { hot: 3, time: 10, end: 12 },
    { hot: 0, time: 30, comment: "Mix in" },
    { hot: 0, time: 5 },
    { hot: 0, time: 64, end: 72, color: 0xffa500 }
];
const datCues = readCues(toArrayBuffer(analysis([{ time: 0.5, number: 1 }], cues)));
assert(datCues.found);
assert.deepEqual(datCues.hotCues.map(cue => [cue.number, cue.time, cue.end]), [[1, 1.5, undefined], [3, 10, 12]]);
assert.deepEqual(datCues.memoryCues.map(cue => cue.time), [5, 30]);
assert.deepEqual(datCues.loops.map(cue => [cue.time, cue.end]), [[64, 72]]);
const extCues = readCues(toArrayBuffer(extendedAnalysis(cues)));
assert.deepEqual(extCues.hotCues[0], { number: 1, time: 1.5, color: 0xff0000, comment: "Drop" });
assert.equal(extCues.memoryCues[1].comment, "Mix in");
assert.equal(extCues.loops[0].color, 0xffa500);
assert.equal(extCues.memoryCues[0].color, null);
assert.deepEqual(readCues(toArrayBuffer(analysis([{ time: 0.5, number: 1 }]))), { hotCues: [], memoryCues: [], loops: [], found: false });

// Serato's database: fields of a 4-letter name and a length, texts in UTF-16.
const field = (name, value) => {
    const data = Buffer.isBuffer(value) ? value : Buffer.from(value, "utf16le").swap16();
    const header = Buffer.alloc(8);
    header.write(name, "latin1");
    header.writeUInt32BE(data.length, 4);
    return Buffer.concat([header, data]);
};
const serato = readSeratoLibrary(toArrayBuffer(Buffer.concat([
    field("vrsn", "2.0/Serato Scratch LIVE Database"),
    field("otrk", Buffer.concat([field("ttyp", "mp3"), field("pfil", "Music/House/Groove.mp3"), field("tsng", "Groove"), field("tart", "DJ A"), field("tbpm", "126.00"), field("tkey", "Am"), field("tlen", "03:45.50")])),
    field("otrk", Buffer.concat([field("pfil", "Music/Alpha.mp3")])),
    field("otrk", Buffer.concat([field("tsng", "No file")]))
])));
assert.deepEqual(serato.tracks.map(track => track.title), ["Alpha.mp3", "Groove"]);
assert.deepEqual(serato.tracks[1], { id: 1, title: "Groove", artist: "DJ A", bpm: 126, key: "Am", path: "/Music/House/Groove.mp3", seconds: 226 });

console.log("Sticks: ok");

// Turning Mixxx's beat grid into rekordbox's
const grid = load("GridMatch.js");
const beatsAt = (bpm, first, count) => Array.from({ length: count }, (_, i) => first + i * 60 / bpm);
const rekordboxGrid = beatsAt(128, 0.025, 300).map(time => Math.round(time * 1000) / 1000 - 0.026);
const plan = mixxx => JSON.parse(JSON.stringify(grid.plan(mixxx, rekordboxGrid)));
assert.deepEqual(plan([]), { action: "wait" });
assert.deepEqual(plan(beatsAt(64, 0.1, 150)), { action: "press", key: "beats_set_double", steps: 1 });
assert.deepEqual(plan(beatsAt(85.333, 0.1, 200)), { action: "press", key: "beats_set_threehalves", steps: 1 });
assert.deepEqual(plan(beatsAt(127.93, 0.1, 300)), { action: "press", key: "beats_adjust_faster", steps: 7 });
assert.deepEqual(plan(beatsAt(128.04, 0.1, 300)), { action: "press", key: "beats_adjust_slower", steps: 4 });
// 0.1 s instead of -0.001 s: about 20 steps of 5 ms earlier
assert.deepEqual(plan(beatsAt(128, 0.1, 300)), { action: "move", key: "beats_translate_move", steps: -20 });
assert.deepEqual(plan(beatsAt(128, -0.0005, 300)), { action: "done" });
// A beat late by a whole beat is in time too.
assert.deepEqual(plan(beatsAt(128, -0.001 + 60 / 128, 300)), { action: "done" });
const drifting = rekordboxGrid.map((time, i) => time + (i > 150 ? (i - 150) * 0.002 : 0));
assert.deepEqual(JSON.parse(JSON.stringify(grid.plan(beatsAt(128, 0, 300), drifting))), { action: "variable" });
assert.deepEqual(JSON.parse(JSON.stringify(grid.plan(beatsAt(128, 0, 300), []))), { action: "none" });

console.log("Grids: ok");

// How far Mixxx moves rekordbox's times, the same as mp3guessenc decides it.
// The files are the start of MP3s of a tone: from LAME, from LAME without
// its Info frame, from FFmpeg, and from LAME with a broken checksum.
const { mp3Case, timingOffset } = await import("../skin/DualScreen/Mp3Delay.mjs");
const caseOf = name => mp3Case(toArrayBuffer(fs.readFileSync(new URL(`./mp3/${name}.mp3`, import.meta.url))));
assert.deepEqual(["lame", "notag", "lavc", "badcrc"].map(caseOf), ["D", "A", "B", "C"]);
assert.equal(mp3Case(toArrayBuffer(Buffer.alloc(100))), "D");
assert.equal(timingOffset("/a/b.MP3", "D", true), 50);
assert.equal(timingOffset("/a/b.mp3", "D", false), 26);
assert.equal(timingOffset("/a/b.mp3", "B", false), 0);
assert.equal(timingOffset("/a/b.m4a", "", true), 48);
assert.equal(timingOffset("/a/b.wav", "", true), 0);

console.log("MP3 delay: ok");
