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
function trackRow(track, id, ids) {
    const row = Buffer.alloc(0x5e + 21 * 2);
    row.writeUInt32LE(ids.key(track.key), 32);
    row.writeUInt32LE(Math.round((track.bpm ?? 0) * 100), 56);
    row.writeUInt32LE(ids.genre(track.genre), 60);
    row.writeUInt32LE(ids.album(track.album), 64);
    row.writeUInt32LE(ids.artist(track.artist), 68);
    row.writeUInt32LE(id, 72);
    row.writeUInt16LE(track.duration ?? 0, 84);
    const values = { 14: track.analysis, 16: track.comment, 17: track.title, 20: track.file };
    const texts = [];
    let end = row.length;
    for (let i = 0; i < 21; i++) {
        const value = text(values[i] ?? "");
        row.writeUInt16LE(end, 0x5e + i * 2);
        texts.push(value);
        end += value.length;
    }
    return { row: Buffer.concat([row, ...texts, Buffer.alloc((4 - end % 4) % 4)]), deleted: track.deleted };
}
// A row that starts with numbers of 32 bits and may end with a text.
function plainRow(numbers, name) {
    const start = Buffer.alloc(numbers.length * 4);
    numbers.forEach((number, i) => start.writeUInt32LE(number, i * 4));
    const row = name === undefined ? start : Buffer.concat([start, text(name)]);
    return { row: Buffer.concat([row, Buffer.alloc((4 - row.length % 4) % 4)]) };
}
function artistRow(id, name) {
    const start = Buffer.from([0x60, 0, 0, 0, 0, 0, 0, 0, 3, 10]);
    start.writeUInt32LE(id, 4);
    return { row: Buffer.concat([start, text(name)]) };
}
function albumRow(id, name) {
    const start = Buffer.alloc(22);
    start.writeUInt16LE(0x80, 0);
    start.writeUInt32LE(id, 12);
    start.writeUInt8(3, 20);
    start.writeUInt8(22, 21);
    return { row: Buffer.concat([start, text(name)]) };
}
// Gives each different name a number, from 1. Tracks without one have 0.
function numbering() {
    const names = [];
    const number = name => {
        if (!name) {
            return 0;
        }
        if (!names.includes(name)) {
            names.push(name);
        }
        return names.indexOf(name) + 1;
    };
    number.rows = toRow => names.map((name, i) => toRow(i + 1, name));
    return number;
}
// Tracks: { file, analysis, deleted } and optionally title, artist, album,
// genre, key, bpm, duration and comment. Puts perPage of them on each page.
// Playlists: { name, tracks } with positions in the list of tracks, or
// { name, playlists } for a folder.
export function database(tracks, perPage = 20, playlists = []) {
    const pageLength = 8192;
    const ids = { key: numbering(), genre: numbering(), album: numbering(), artist: numbering() };
    const trackRows = tracks.map((track, i) => trackRow(track, i + 1, ids));
    const treeRows = [];
    const entryRows = [];
    const addPlaylists = (list, parent) => list.forEach((playlist, i) => {
        const id = treeRows.length + 1;
        treeRows.push(plainRow([parent, 0, i, id, playlist.playlists ? 1 : 0], playlist.name));
        playlist.tracks?.forEach((track, position) => entryRows.push(plainRow([position + 1, track + 1, id])));
        addPlaylists(playlist.playlists ?? [], id);
    });
    addPlaylists(playlists, 0);
    // Another table first, then the tracks, as rekordbox does not promise an order.
    const tables = [
        [7, treeRows, 20],
        [0, trackRows, perPage],
        [1, ids.genre.rows((id, name) => plainRow([id], name)), 20],
        [2, ids.artist.rows(artistRow), 20],
        [3, ids.album.rows(albumRow), 20],
        [5, ids.key.rows((id, name) => plainRow([id, id], name)), 20],
        [8, entryRows, 100],
    ];
    const header = Buffer.alloc(pageLength);
    header.writeUInt32LE(pageLength, 4);
    header.writeUInt32LE(tables.length, 8);
    const pages = [header];
    tables.forEach(([type, rows, rowsPerPage], i) => {
        const first = pages.length;
        // Each table starts with an index page.
        const index = Buffer.alloc(pageLength, 0xff);
        index.writeUInt32LE(0, 0);
        index.writeUInt32LE(first, 4);
        index.writeUInt32LE(type, 8);
        index.writeUInt32LE(first + 1, 12);
        index.writeUInt8(0x64, 0x1b);
        pages.push(index);
        for (let at = 0; at < rows.length; at += rowsPerPage) {
            pages.push(dataPage(pageLength, pages.length, type, rows.slice(at, at + rowsPerPage)));
        }
        header.writeUInt32LE(type, 0x1c + i * 16);
        header.writeUInt32LE(first, 0x1c + i * 16 + 8);
        header.writeUInt32LE(pages.length - 1, 0x1c + i * 16 + 12);
    });
    return Buffer.concat(pages);
}
function dataPage(pageLength, number, type, rows) {
    const page = Buffer.alloc(pageLength);
    page.writeUInt32LE(number, 4);
    page.writeUInt32LE(type, 8);
    page.writeUInt32LE(number + 1, 12);
    // 13 bits of rows, then 11 bits of rows in use.
    const inUse = rows.filter(({ deleted }) => !deleted).length;
    const counts = rows.length | inUse << 13;
    page.writeUInt16LE(counts & 0xffff, 0x18);
    page.writeUInt8(counts >> 16, 0x1a);
    page.writeUInt8(0x24, 0x1b);
    let at = 0;
    rows.forEach(({ row, deleted }, i) => {
        row.copy(page, 0x28 + at);
        const group = pageLength - (i >> 4) * 0x24;
        page.writeUInt16LE(at, group - 6 - 2 * (i % 16));
        if (!deleted) {
            page.writeUInt16LE(page.readUInt16LE(group - 4) | 1 << i % 16, group - 4);
        }
        at += row.length;
    });
    return page;
}
// Beats: { time, number }. Hot cues: { number, time }.
export function analysis(beats, hotCues = []) {
    const section = (name, extra) => {
        const header = Buffer.alloc(12);
        header.write(name, "latin1");
        header.writeUInt32BE(12, 4);
        header.writeUInt32BE(12 + extra.length, 8);
        return Buffer.concat([header, extra]);
    };
    const grid = Buffer.alloc(12 + beats.length * 8);
    grid.writeUInt32BE(0x80000, 4);
    grid.writeUInt32BE(beats.length, 8);
    beats.forEach(({ time, number }, i) => {
        grid.writeUInt16BE(number, 12 + i * 8);
        grid.writeUInt32BE(Math.round(time * 1000), 16 + i * 8);
    });
    const cues = Buffer.alloc(12 + hotCues.length * 56);
    cues.writeUInt32BE(1, 0);
    cues.writeUInt16BE(hotCues.length, 6);
    hotCues.forEach(({ time, number }, i) => {
        const at = 12 + i * 56;
        cues.write("PCPT", at, "latin1");
        cues.writeUInt32BE(28, at + 4);
        cues.writeUInt32BE(56, at + 8);
        cues.writeUInt32BE(number, at + 12);
        cues.writeUInt8(1, at + 28);
        cues.writeUInt32BE(Math.round(time * 1000), at + 32);
    });
    const body = Buffer.concat([section("PPTH", Buffer.alloc(20)), section("PQTZ", grid), section("PCOB", cues)]);
    const start = Buffer.alloc(28);
    start.write("PMAI", "latin1");
    start.writeUInt32BE(28, 4);
    start.writeUInt32BE(28 + body.length, 8);
    return Buffer.concat([start, body]);
}
// Tracks: { file, beats, hotCues } and what database() takes.
export function writeStick(root, tracks, playlists) {
    const entries = tracks.map((track, i) => {
        const analysisPath = `/PIONEER/USBANLZ/P00${i}/0000000${i}/ANLZ0000.DAT`;
        fs.mkdirSync(path.dirname(root + analysisPath), { recursive: true });
        fs.writeFileSync(root + analysisPath, analysis(track.beats, track.hotCues));
        return { ...track, analysis: analysisPath };
    });
    fs.mkdirSync(`${root}/PIONEER/rekordbox`, { recursive: true });
    fs.writeFileSync(`${root}/PIONEER/rekordbox/export.pdb`, database(entries, 20, playlists));
}
