// Reads which beat of its bar every beat is from a rekordbox USB stick. Mixxx
// imports the beats themselves, but not these numbers.
// File formats: https://djl-analysis.deepsymmetry.org/rekordbox-export-analysis/

const trackTable = 0;
const analyzePathString = 14;
const filePathString = 20;

// A text of a row in export.pdb.
function readText(view, at) {
    const kind = view.getUint8(at);
    let text = "";
    if (kind & 1) {
        // Short ASCII: the length includes this byte.
        for (let i = 1; i < kind >> 1; i++) {
            text += String.fromCharCode(view.getUint8(at + i));
        }
        return text;
    }
    const end = at + view.getUint16(at + 1, true);
    const wide = kind === 0x90;
    for (let i = at + 4; i + (wide ? 1 : 0) < end; i += wide ? 2 : 1) {
        text += String.fromCharCode(wide ? view.getUint16(i, true) : view.getUint8(i));
    }
    return text;
}

// A Mac can spell the same file name with other characters than rekordbox did.
export function normalizePath(path) {
    return path.normalize("NFC").toLowerCase();
}

// Returns an object that gives the analysis file for each track file, both as
// paths from the top of the stick. The argument is the content of export.pdb.
export function readAnalysisPaths(buffer) {
    const view = new DataView(buffer);
    const paths = {};
    const pageLength = view.getUint32(4, true);
    const pageCount = Math.floor(buffer.byteLength / pageLength);
    const tableCount = view.getUint32(8, true);
    for (let table = 0; table < tableCount; table++) {
        const entry = 0x1c + table * 16;
        if (view.getUint32(entry, true) !== trackTable) {
            continue;
        }
        let page = view.getUint32(entry + 8, true);
        const lastPage = view.getUint32(entry + 12, true);
        // Never visit more pages than there are, in case of a damaged file.
        for (let visited = 0; visited < pageCount && page < pageCount; visited++) {
            readTrackPage(view, page * pageLength, pageLength, paths);
            if (page === lastPage) {
                break;
            }
            page = view.getUint32(page * pageLength + 12, true);
        }
    }
    return paths;
}

function readTrackPage(view, start, length, paths) {
    const isIndexPage = view.getUint8(start + 0x1b) & 0x40;
    if (isIndexPage) {
        return;
    }
    const rowCount = view.getUint16(start + 0x18, true) & 0x1fff;
    for (let i = 0; i < rowCount; i++) {
        // Rows are listed backwards from the end of the page, 16 to a group.
        const group = start + length - Math.floor(i / 16) * 0x24;
        const inUse = view.getUint16(group - 4, true) >> (i % 16) & 1;
        if (!inUse) {
            continue;
        }
        const row = start + 0x28 + view.getUint16(group - 6 - 2 * (i % 16), true);
        const text = index => readText(view, row + view.getUint16(row + 0x5e + 2 * index, true));
        paths[normalizePath(text(filePathString))] = text(analyzePathString);
    }
}

// Returns the times in seconds and the numbers in the bar (1-4) of all beats.
// The argument is the content of an ANLZ0000.DAT file.
export function readBeatNumbers(buffer) {
    const view = new DataView(buffer);
    const beatGridTag = 0x5051545a; // "PQTZ"
    let at = view.getUint32(4);
    while (at + 12 <= buffer.byteLength) {
        const tagLength = view.getUint32(at + 8);
        if (view.getUint32(at) === beatGridTag) {
            const count = view.getUint32(at + 20);
            const beats = { times: [], numbers: [] };
            for (let i = 0; i < count; i++) {
                const beat = at + 24 + i * 8;
                beats.numbers.push(view.getUint16(beat));
                beats.times.push(view.getUint32(beat + 4) / 1000);
            }
            return beats;
        }
        if (tagLength < 12) {
            break;
        }
        at += tagLength;
    }
    return { times: [], numbers: [] };
}
