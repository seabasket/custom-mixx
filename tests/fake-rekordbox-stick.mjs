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
function trackRow(filePath, analyzePath) {
    const row = Buffer.alloc(0x5e + 21 * 2);
    const texts = [];
    let end = row.length;
    for (let i = 0; i < 21; i++) {
        const value = text(i === 14 ? analyzePath : i === 20 ? filePath : "");
        row.writeUInt16LE(end, 0x5e + i * 2);
        texts.push(value);
        end += value.length;
    }
    return Buffer.concat([row, ...texts, Buffer.alloc((4 - end % 4) % 4)]);
}
// Tracks: { file, analysis, deleted }. Puts perPage of them on each page.
export function database(tracks, perPage = 20) {
    const pageLength = 8192;
    const header = Buffer.alloc(pageLength);
    header.writeUInt32LE(pageLength, 4);
    header.writeUInt32LE(2, 8);
    const pageCount = Math.ceil(tracks.length / perPage);
    // Another table first, then the tracks: an index page and data pages.
    [[7, 1, 1], [0, 1, 1 + pageCount]].forEach(([type, first, last], i) => {
        header.writeUInt32LE(type, 0x1c + i * 16);
        header.writeUInt32LE(first, 0x1c + i * 16 + 8);
        header.writeUInt32LE(last, 0x1c + i * 16 + 12);
    });
    const index = Buffer.alloc(pageLength, 0xff);
    index.writeUInt32LE(2, 12);
    index.writeUInt8(0x64, 0x1b);
    const pages = [header, index];
    for (let p = 0; p < pageCount; p++) {
        const page = Buffer.alloc(pageLength);
        const rows = tracks.slice(p * perPage, (p + 1) * perPage);
        page.writeUInt32LE(p + 3, 12);
        // 13 bits of rows, then 11 bits of rows in use.
        const inUse = rows.filter(track => !track.deleted).length;
        const counts = rows.length | inUse << 13;
        page.writeUInt16LE(counts & 0xffff, 0x18);
        page.writeUInt8(counts >> 16, 0x1a);
        page.writeUInt8(0x24, 0x1b);
        let at = 0;
        rows.forEach((track, i) => {
            const row = trackRow(track.file, track.analysis);
            row.copy(page, 0x28 + at);
            const group = pageLength - (i >> 4) * 0x24;
            page.writeUInt16LE(at, group - 6 - 2 * (i % 16));
            if (!track.deleted) {
                page.writeUInt16LE(page.readUInt16LE(group - 4) | 1 << i % 16, group - 4);
            }
            at += row.length;
        });
        pages.push(page);
    }
    return Buffer.concat(pages);
}
export function analysis(beats) {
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
    const body = Buffer.concat([section("PPTH", Buffer.alloc(20)), section("PQTZ", grid)]);
    const start = Buffer.alloc(28);
    start.write("PMAI", "latin1");
    start.writeUInt32BE(28, 4);
    start.writeUInt32BE(28 + body.length, 8);
    return Buffer.concat([start, body]);
}
// Tracks: { file, beats }.
export function writeStick(root, tracks) {
    const entries = tracks.map(({ file, beats }, i) => {
        const analysisPath = `/PIONEER/USBANLZ/P00${i}/0000000${i}/ANLZ0000.DAT`;
        fs.mkdirSync(path.dirname(root + analysisPath), { recursive: true });
        fs.writeFileSync(root + analysisPath, analysis(beats));
        return { file, analysis: analysisPath };
    });
    fs.mkdirSync(`${root}/PIONEER/rekordbox`, { recursive: true });
    fs.writeFileSync(`${root}/PIONEER/rekordbox/export.pdb`, database(entries));
}
