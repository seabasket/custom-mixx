// Reads a rekordbox USB stick: which beat of its bar every beat is, the cues,
// and the tracks and playlists for the browser. Mixxx imports the beats and
// hot cues itself, but not the bar numbers, and it puts memory cues on pads.
// File formats: https://djl-analysis.deepsymmetry.org/rekordbox-export-analysis/

const tables = { tracks: 0, genres: 1, artists: 2, keys: 5, playlistTree: 7, playlistEntries: 8 };
// Texts of a track row
const analyzePathString = 14;
const titleString = 17;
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

// Calls read with the start of every row in use of a table in export.pdb.
function forEachRow(view, type, read) {
    const pageLength = view.getUint32(4, true);
    const pageCount = Math.floor(view.byteLength / pageLength);
    const tableCount = view.getUint32(8, true);
    for (let table = 0; table < tableCount; table++) {
        const entry = 0x1c + table * 16;
        if (view.getUint32(entry, true) !== type) {
            continue;
        }
        let page = view.getUint32(entry + 8, true);
        const lastPage = view.getUint32(entry + 12, true);
        // Never visit more pages than there are, in case of a damaged file.
        for (let visited = 0; visited < pageCount && page < pageCount; visited++) {
            readPage(view, page * pageLength, pageLength, read);
            if (page === lastPage) {
                break;
            }
            page = view.getUint32(page * pageLength + 12, true);
        }
    }
}

function readPage(view, start, length, read) {
    const isIndexPage = view.getUint8(start + 0x1b) & 0x40;
    if (isIndexPage) {
        return;
    }
    const rowCount = view.getUint16(start + 0x18, true) & 0x1fff;
    for (let i = 0; i < rowCount; i++) {
        // Rows are listed backwards from the end of the page, 16 to a group.
        const group = start + length - Math.floor(i / 16) * 0x24;
        const inUse = view.getUint16(group - 4, true) >> (i % 16) & 1;
        if (inUse) {
            read(start + 0x28 + view.getUint16(group - 6 - 2 * (i % 16), true));
        }
    }
}

function trackText(view, row, index) {
    return readText(view, row + view.getUint16(row + 0x5e + 2 * index, true));
}

// Returns an object that gives the analysis file for each track file, both as
// paths from the top of the stick. The argument is the content of export.pdb.
export function readAnalysisPaths(buffer) {
    const tracks = readTrackFiles(buffer);
    const paths = {};
    Object.keys(tracks).forEach(path => {
        paths[path] = tracks[path].analysis;
    });
    return paths;
}

// Returns an object that gives, for each track file, its analysis file and the
// key that rekordbox found.
export function readTrackFiles(buffer) {
    const view = new DataView(buffer);
    const keys = {};
    forEachRow(view, tables.keys, row => {
        keys[view.getUint32(row, true)] = readText(view, row + 8);
    });
    const tracks = {};
    forEachRow(view, tables.tracks, row => {
        tracks[normalizePath(trackText(view, row, filePathString))] = {
            analysis: trackText(view, row, analyzePathString),
            key: keys[view.getUint32(row + 0x20, true)] ?? ""
        };
    });
    return tracks;
}

// The tracks and playlists on the stick, for the browser.
//   tracks: { id, title, artist, genre, bpm, key, path, seconds }, sorted by title
//   playlists: { id, parent, name, folder, order }; parent 0 is the top
//   entries: the track ids of each playlist, in order
export function readLibrary(buffer) {
    const view = new DataView(buffer);
    const names = type => {
        const byId = {};
        forEachRow(view, type, row => {
            if (type === tables.artists) {
                const far = view.getUint16(row, true) === 0x64;
                byId[view.getUint32(row + 4, true)] = readText(view, row + (far ? view.getUint16(row + 0x0a, true) : view.getUint8(row + 9)));
            } else {
                byId[view.getUint32(row, true)] = readText(view, row + (type === tables.genres ? 4 : 8));
            }
        });
        return byId;
    };
    const artists = names(tables.artists);
    const genres = names(tables.genres);
    const keys = names(tables.keys);
    const tracks = [];
    forEachRow(view, tables.tracks, row => {
        const path = trackText(view, row, filePathString);
        tracks.push({
            id: view.getUint32(row + 0x48, true),
            title: trackText(view, row, titleString) || path.slice(path.lastIndexOf("/") + 1),
            artist: artists[view.getUint32(row + 0x44, true)] ?? "",
            genre: genres[view.getUint32(row + 0x3c, true)] ?? "",
            bpm: view.getUint32(row + 0x38, true) / 100,
            key: keys[view.getUint32(row + 0x20, true)] ?? "",
            path: path,
            seconds: view.getUint16(row + 0x54, true)
        });
    });
    tracks.sort((a, b) => a.title.localeCompare(b.title, undefined, { sensitivity: "base" }));
    const playlists = [];
    forEachRow(view, tables.playlistTree, row => {
        playlists.push({
            parent: view.getUint32(row, true),
            order: view.getUint32(row + 8, true),
            id: view.getUint32(row + 12, true),
            folder: view.getUint32(row + 16, true) !== 0,
            name: readText(view, row + 20)
        });
    });
    playlists.sort((a, b) => a.order - b.order);
    const rows = [];
    forEachRow(view, tables.playlistEntries, row => {
        rows.push({ index: view.getUint32(row, true), track: view.getUint32(row + 4, true), playlist: view.getUint32(row + 8, true) });
    });
    rows.sort((a, b) => a.index - b.index);
    const entries = {};
    for (const entry of rows) {
        if (!entries[entry.playlist]) {
            entries[entry.playlist] = [];
        }
        entries[entry.playlist].push(entry.track);
    }
    return { tracks, playlists, entries };
}

// The sections of an analysis file (ANLZ0000.DAT or .EXT), by their names.
function forEachSection(view, read) {
    let at = view.getUint32(4);
    while (at + 12 <= view.byteLength) {
        const tagLength = view.getUint32(at + 8);
        const name = String.fromCharCode(view.getUint8(at), view.getUint8(at + 1), view.getUint8(at + 2), view.getUint8(at + 3));
        read(name, at, Math.min(at + tagLength, view.byteLength));
        if (tagLength < 12) {
            break;
        }
        at += tagLength;
    }
}

// Returns the times in seconds and the numbers in the bar (1-4) of all beats.
// The argument is the content of an ANLZ0000.DAT file.
export function readBeatNumbers(buffer) {
    const view = new DataView(buffer);
    let beats = null;
    forEachSection(view, (name, at) => {
        if (name !== "PQTZ" || beats) {
            return;
        }
        const count = view.getUint32(at + 20);
        beats = { times: [], numbers: [] };
        for (let i = 0; i < count; i++) {
            const beat = at + 24 + i * 8;
            beats.numbers.push(view.getUint16(beat));
            beats.times.push(view.getUint32(beat + 4) / 1000);
        }
    });
    return beats ?? { times: [], numbers: [] };
}

// Returns the cues of an analysis file, with times in seconds:
//   hotCues: { number (1 is A), time, end (loops only), color, comment }
//   memoryCues: { time, color, comment }
//   loops: { time, end, color, comment }, the memory loops
//   found: whether the file has any list of cues
// The .EXT file has the colours and comments. rekordbox writes the same cues
// to the .DAT file without them.
export function readCues(buffer) {
    const view = new DataView(buffer);
    const cues = { hotCues: [], memoryCues: [], loops: [], found: false };
    const add = (isHotCueList, number, kind, time, end, color, comment) => {
        const loop = kind === 2 && end > time;
        const cue = { time: time / 1000, color: color, comment: comment };
        if (loop) {
            cue.end = end / 1000;
        }
        if (isHotCueList && number > 0) {
            cue.number = number;
            cues.hotCues.push(cue);
        } else if (!isHotCueList) {
            (loop ? cues.loops : cues.memoryCues).push(cue);
        }
    };
    forEachSection(view, (name, at, end) => {
        if (name !== "PCOB" && name !== "PCO2") {
            return;
        }
        cues.found = true;
        const extended = name === "PCO2";
        const isHotCueList = view.getUint32(at + 12) === 1;
        const count = view.getUint16(at + (extended ? 16 : 18));
        let entry = at + view.getUint32(at + 4);
        for (let i = 0; i < count && entry + 40 <= end; i++) {
            const entryLength = view.getUint32(entry + 8);
            const entryEnd = Math.min(entry + entryLength, end);
            if (extended) {
                const commentLength = entry + 44 <= entryEnd ? view.getUint32(entry + 40) : 0;
                let comment = "";
                for (let c = entry + 44; c + 1 < Math.min(entry + 44 + commentLength, entryEnd); c += 2) {
                    const code = view.getUint16(c);
                    if (code === 0) {
                        break;
                    }
                    comment += String.fromCharCode(code);
                }
                const colorAt = entry + 44 + commentLength;
                let color = null;
                if (colorAt + 4 <= entryEnd && view.getUint8(colorAt) !== 0) {
                    color = (view.getUint8(colorAt + 1) << 16) | (view.getUint8(colorAt + 2) << 8) | view.getUint8(colorAt + 3);
                }
                add(isHotCueList, view.getUint32(entry + 12), view.getUint8(entry + 16), view.getUint32(entry + 20), view.getUint32(entry + 24), color, comment);
            } else {
                add(isHotCueList, view.getUint32(entry + 12), view.getUint8(entry + 28), view.getUint32(entry + 32), view.getUint32(entry + 36), null, "");
            }
            if (entryLength < 12) {
                break;
            }
            entry += entryLength;
        }
    });
    const byTime = (a, b) => a.time - b.time;
    cues.hotCues.sort((a, b) => a.number - b.number);
    cues.memoryCues.sort(byTime);
    cues.loops.sort(byTime);
    return cues;
}
