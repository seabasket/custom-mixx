// Tests which beats are the first of a bar: node tests/bars.test.mjs
import assert from "node:assert";
import fs from "node:fs";
import vm from "node:vm";
import { normalizePath, readAnalysisPaths, readBeatNumbers } from "../skin/DualScreen/RekordboxGrid.mjs";
import { analysis, database } from "./fake-rekordbox-stick.mjs";

const toArrayBuffer = buffer => new Uint8Array(buffer).buffer;
const source = fs.readFileSync(new URL("../skin/DualScreen/BarNumbers.js", import.meta.url), "utf8");
const context = vm.createContext({});
vm.runInContext(source.replace(".pragma library", ""), context);
const count = (...args) => Array.from(context.count(...args));

// The database: several pages, more than 16 rows on a page, a deleted row,
// long names and names that are not ASCII.
const tracks = Array.from({ length: 50 }, (_, i) => ({ file: `/Contents/Artist/Track ${i}.mp3`, analysis: `/PIONEER/USBANLZ/P0/${i}/ANLZ0000.DAT` }));
tracks[17].deleted = true;
tracks[20].file = "/Contents/Beyonc\u00e9/D\u00e9j\u00e0 Vu.mp3";
tracks[21].file = `/Contents/${"long ".repeat(40)}.mp3`;
const paths = readAnalysisPaths(toArrayBuffer(database(tracks)));
assert.equal(Object.keys(paths).length, 49);
assert(!(normalizePath(tracks[17].file) in paths));
for (const i of [0, 15, 16, 21, 49]) {
    assert.equal(paths[normalizePath(tracks[i].file)], tracks[i].analysis);
}
// The way a Mac spells it
assert.equal(paths[normalizePath(tracks[20].file.normalize("NFD"))], tracks[20].analysis);

// The beat grid: the first beat in the file is the third of its bar.
const beats = Array.from({ length: 12 }, (_, i) => ({ time: 1 + i * 0.5, number: (i + 2) % 4 + 1 }));
const rekordbox = readBeatNumbers(toArrayBuffer(analysis(beats)));
assert.deepEqual(rekordbox.numbers.slice(0, 4), [3, 4, 1, 2]);
assert.equal(rekordbox.times[1], 1.5);

// Mixxx has beats before and after the ones of rekordbox, 26 ms earlier.
const mixxxBeats = Array.from({ length: 16 }, (_, i) => i * 0.5 - 0.026);
assert.deepEqual(count(mixxxBeats, rekordbox), [1, 2, 3, 4, 1, 2, 3, 4, 1, 2, 3, 4, 1, 2, 3, 4]);

// A bar of two beats in the middle, as after a corrected grid
const corrected = { times: beats.map(beat => beat.time), numbers: [1, 2, 3, 4, 1, 2, 1, 2, 3, 4, 1, 2] };
assert.deepEqual(count(corrected.times, corrected), corrected.numbers);

// Without rekordbox, and without beats
const none = { times: [], numbers: [] };
assert.deepEqual(count([0, 1, 2, 3, 4, 5], none), [1, 2, 3, 4, 1, 2]);
assert.deepEqual(count([], none), []);
assert.deepEqual(count([], rekordbox), []);

console.log("Bars: ok");
