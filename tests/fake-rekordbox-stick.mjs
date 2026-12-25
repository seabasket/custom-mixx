// Writes the parts of a rekordbox stick that the skin reads.
import fs from "node:fs";
import path from "node:path";

function text(value) {
    if (/^[\x00-\x7f]*$/.test(value) && value.length < 126) {
        return Buffer.concat([Buffer.from([(value.length + 1) << 1 | 1]), Buffer.from(value, "latin1")]);
    }
    const wide = !/^[\x00-\x7f]*$/.test(value);
    const body = Buffer.from(value, wide ? "utf16le" : "latin1");
    const header = Buffer.from([wide ? 0x90 : 0x40, 0, 0, 0]);
    header.writeUInt16LE(body.length + 4, 1);
    return Buffer.concat([header, body]);
}
const pad = buffer => Buffer.concat([buffer, Buffer.alloc((4 - buffer.length % 4) % 4)]);

// Track: { file, analysis, title, artist (id), genre (id), key (id), bpm, id, seconds }
function trackRow(track) {
    const row = Buffer.alloc(0x5e + 21 * 2);
    row.writeUInt32LE(track.key ?? 0, 0x20);
    row.writeUInt32LE(Math.round((track.bpm ?? 0) * 100), 0x38);
    row.writeUInt32LE(track.genre ?? 0, 0x3c);
    row.writeUInt32LE(track.artist ?? 0, 0x44);
    row.writeUInt32LE(track.id ?? 0, 0x48);
    row.writeUInt16LE(track.seconds ?? 0, 0x54);
    const texts = [];
    let end = row.length;
    for (let i = 0; i < 21; i++) {
        const value = text({ 14: track.analysis, 17: track.title, 20: track.file }[i] ?? "");
        row.writeUInt16LE(end, 0x5e + i * 2);
        texts.push(value);
        end += value.length;
    }
    return pad(Buffer.concat([row, ...texts]));
}
function artistRow({ id, name }) {
    const row = Buffer.alloc(10);
    row.writeUInt16LE(0x60, 0);
    row.writeUInt32LE(id, 4);
    row.writeUInt8(3, 8);
    row.writeUInt8(10, 9);
    return pad(Buffer.concat([row, text(name)]));
}
function keyRow({ id, name }) {
    const row = Buffer.alloc(8);
    row.writeUInt32LE(id, 0);
    row.writeUInt32LE(id, 4);
    return pad(Buffer.concat([row, text(name)]));
}
function genreRow({ id, name }) {
    const row = Buffer.alloc(4);
    row.writeUInt32LE(id, 0);
    return pad(Buffer.concat([row, text(name)]));
}
function playlistRow({ id, parent, order, folder, name }) {
    const row = Buffer.alloc(20);
    row.writeUInt32LE(parent ?? 0, 0);
    row.writeUInt32LE(order ?? 0, 8);
    row.writeUInt32LE(id, 12);
    row.writeUInt32LE(folder ? 1 : 0, 16);
    return pad(Buffer.concat([row, text(name)]));
}
function entryRow({ index, track, playlist }) {
    const row = Buffer.alloc(12);
    row.writeUInt32LE(index, 0);
    row.writeUInt32LE(track, 4);
    row.writeUInt32LE(playlist, 8);
    return row;
}

// The tracks, or { tracks, genres, artists, keys, playlists, entries }. Rows marked
// deleted are left out of use. Puts perPage rows on each page.
export function database(content, perPage = 20) {
    const library = Array.isArray(content) ? { tracks: content } : content;
    const pageLength = 8192;
    const tables = [
        [0, (library.tracks ?? []).map(track => [trackRow(track), track.deleted])],
        [1, (library.genres ?? []).map(genre => [genreRow(genre)])],
        [2, (library.artists ?? []).map(artist => [artistRow(artist)])],
        [5, (library.keys ?? []).map(key => [keyRow(key)])],
        [7, (library.playlists ?? []).map(playlist => [playlistRow(playlist)])],
        [8, (library.entries ?? []).map(entry => [entryRow(entry)])]
    ];
    const header = Buffer.alloc(pageLength);
    header.writeUInt32LE(pageLength, 4);
    header.writeUInt32LE(tables.length, 8);
    const pages = [header];
    tables.forEach(([type, rows], table) => {
        // Each table starts with an index page, then its data pages.
        const first = pages.length;
        const dataPages = Math.max(1, Math.ceil(rows.length / perPage));
        const last = first + dataPages;
        header.writeUInt32LE(type, 0x1c + table * 16);
        header.writeUInt32LE(first, 0x1c + table * 16 + 8);
        header.writeUInt32LE(last, 0x1c + table * 16 + 12);
        const index = Buffer.alloc(pageLength, 0xff);
        index.writeUInt32LE(first + 1, 12);
        index.writeUInt8(0x64, 0x1b);
        pages.push(index);
        for (let p = 0; p < dataPages; p++) {
            const page = Buffer.alloc(pageLength);
            const pageRows = rows.slice(p * perPage, (p + 1) * perPage);
            page.writeUInt32LE(pages.length + 1, 12);
            // 13 bits of rows, then 11 bits of rows in use.
            const inUse = pageRows.filter(([, deleted]) => !deleted).length;
            const counts = pageRows.length | inUse << 13;
            page.writeUInt16LE(counts & 0xffff, 0x18);
            page.writeUInt8(counts >> 16, 0x1a);
            page.writeUInt8(0x24, 0x1b);
            let at = 0;
            pageRows.forEach(([row, deleted], i) => {
                row.copy(page, 0x28 + at);
                const group = pageLength - (i >> 4) * 0x24;
                page.writeUInt16LE(at, group - 6 - 2 * (i % 16));
                if (!deleted) {
                    page.writeUInt16LE(page.readUInt16LE(group - 4) | 1 << i % 16, group - 4);
                }
                at += row.length;
            });
            pages.push(page);
        }
    });
    return Buffer.concat(pages);
}

function section(name, headerExtra, body) {
    const header = Buffer.alloc(12);
    header.write(name, "latin1");
    header.writeUInt32BE(12 + headerExtra.length, 4);
    header.writeUInt32BE(12 + headerExtra.length + body.length, 8);
    return Buffer.concat([header, headerExtra, body]);
}
function file(sections) {
    const body = Buffer.concat(sections);
    const start = Buffer.alloc(28);
    start.write("PMAI", "latin1");
    start.writeUInt32BE(28, 4);
    start.writeUInt32BE(28 + body.length, 8);
    return Buffer.concat([start, body]);
}
// Cues: { hot, time, end } with hot 0 for memory cues and loops, times in seconds.
function cueLists(cues, write) {
    return [0, 1].map(type => write(type, cues.filter(cue => (cue.hot > 0) === (type === 1))));
}
function datCues(type, cues) {
    const entries = cues.map(cue => {
        const entry = Buffer.alloc(56);
        entry.write("PCPT", "latin1");
        entry.writeUInt32BE(28, 4);
        entry.writeUInt32BE(56, 8);
        entry.writeUInt32BE(cue.hot, 12);
        entry.writeUInt32BE(1, 16);
        entry.writeUInt8(cue.end ? 2 : 1, 28);
        entry.writeUInt32BE(Math.round(cue.time * 1000), 32);
        entry.writeUInt32BE(cue.end ? Math.round(cue.end * 1000) : 0xffffffff, 36);
        return entry;
    });
    const extra = Buffer.alloc(12);
    extra.writeUInt32BE(type, 0);
    extra.writeUInt16BE(entries.length, 6);
    return section("PCOB", extra, Buffer.concat(entries));
}
function extCues(type, cues) {
    const entries = cues.map(cue => {
        const comment = cue.comment ? Buffer.from(cue.comment + "\0", "utf16le").swap16() : Buffer.alloc(0);
        const entry = Buffer.alloc(44 + comment.length + 4 + 4);
        entry.write("PCP2", "latin1");
        entry.writeUInt32BE(16, 4);
        entry.writeUInt32BE(entry.length, 8);
        entry.writeUInt32BE(cue.hot, 12);
        entry.writeUInt8(cue.end ? 2 : 1, 16);
        entry.writeUInt32BE(Math.round(cue.time * 1000), 20);
        entry.writeUInt32BE(cue.end ? Math.round(cue.end * 1000) : 0xffffffff, 24);
        entry.writeUInt32BE(comment.length, 40);
        comment.copy(entry, 44);
        if (cue.color !== undefined) {
            entry.writeUInt8(1, 44 + comment.length);
            entry.writeUInt8(cue.color >> 16 & 0xff, 45 + comment.length);
            entry.writeUInt8(cue.color >> 8 & 0xff, 46 + comment.length);
            entry.writeUInt8(cue.color & 0xff, 47 + comment.length);
        }
        return entry;
    });
    const extra = Buffer.alloc(8);
    extra.writeUInt32BE(type, 0);
    extra.writeUInt16BE(entries.length, 4);
    return section("PCO2", extra, Buffer.concat(entries));
}

// The .DAT file: the beat grid, then the cues without colours.
// Without cues, it has no lists of cues at all.
export function analysis(beats, cues = null) {
    const grid = Buffer.alloc(beats.length * 8);
    beats.forEach(({ time, number }, i) => {
        grid.writeUInt16BE(number, i * 8);
        grid.writeUInt32BE(Math.round(time * 1000), 4 + i * 8);
    });
    const gridHeader = Buffer.alloc(12);
    gridHeader.writeUInt32BE(0x80000, 4);
    gridHeader.writeUInt32BE(beats.length, 8);
    return file([section("PPTH", Buffer.alloc(0), Buffer.alloc(20)), section("PQTZ", gridHeader, grid), ...(cues ? cueLists(cues, datCues) : [])]);
}
// The .EXT file: the cues with colours and comments.
export function extendedAnalysis(cues) {
    return file(cueLists(cues, extCues));
}
// Tracks: { file, beats, cues }.
export function writeStick(root, tracks) {
    const entries = tracks.map(({ file: trackFile, beats, cues }, i) => {
        const analysisPath = `/PIONEER/USBANLZ/P00${i}/0000000${i}/ANLZ0000.DAT`;
        fs.mkdirSync(path.dirname(root + analysisPath), { recursive: true });
        fs.writeFileSync(root + analysisPath, analysis(beats, cues));
        if (cues) {
            fs.writeFileSync(root + analysisPath.replace(".DAT", ".EXT"), extendedAnalysis(cues));
        }
        return { file: trackFile, analysis: analysisPath, id: i + 1, title: path.basename(trackFile) };
    });
    fs.mkdirSync(`${root}/PIONEER/rekordbox`, { recursive: true });
    fs.writeFileSync(`${root}/PIONEER/rekordbox/export.pdb`, database(entries));
}
