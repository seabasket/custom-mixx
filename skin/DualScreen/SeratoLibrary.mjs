// Reads the tracks of a Serato USB stick, from "_Serato_/database V2", and its
// crates, in the same shape as readLibrary in RekordboxGrid.mjs. Serato keeps
// each path from the top of the drive the database is on.
import { normalizePath } from "./RekordboxGrid.mjs";
import { compareNames } from "./TrackOrder.mjs";

function readFields(view, start, end, read) {
    let at = start;
    while (at + 8 <= end) {
        const name = String.fromCharCode(view.getUint8(at), view.getUint8(at + 1), view.getUint8(at + 2), view.getUint8(at + 3));
        const length = view.getUint32(at + 4);
        const dataEnd = Math.min(at + 8 + length, end);
        read(name, at + 8, dataEnd);
        at = dataEnd;
    }
}

function readText(view, start, end) {
    let text = "";
    for (let i = start; i + 1 < end; i += 2) {
        text += String.fromCharCode(view.getUint16(i));
    }
    return text;
}

function trackPath(text) {
    return "/" + text.replace(/^\/+/, "");
}

// The paths of the tracks in a file of _Serato_/Subcrates, in order.
function readCrate(buffer) {
    const view = new DataView(buffer);
    const paths = [];
    readFields(view, 0, view.byteLength, (name, start, end) => {
        if (name === "otrk") {
            readFields(view, start, end, (field, fieldStart, fieldEnd) => {
                if (field === "ptrk") {
                    paths.push(trackPath(readText(view, fieldStart, fieldEnd)));
                }
            });
        }
    });
    return paths;
}

// Adds the crates to a library. They are { name, buffer }, where the name of a
// crate inside another one is "Outer%%Inner". A crate can have both tracks and
// crates in it, so a folder can have entries here.
function addCrates(library, crates) {
    const ids = {};
    library.tracks.forEach(track => {
        ids[normalizePath(track.path)] = track.id;
    });
    const byName = {};
    const playlistOf = fullName => {
        if (byName[fullName]) {
            return byName[fullName];
        }
        const split = fullName.lastIndexOf("%%");
        const parent = split > 0 ? playlistOf(fullName.slice(0, split)) : null;
        if (parent) {
            parent.folder = true;
        }
        const playlist = { id: library.playlists.length + 1, parent: parent?.id ?? 0, name: split > 0 ? fullName.slice(split + 2) : fullName, folder: false, order: 0 };
        library.playlists.push(playlist);
        byName[fullName] = playlist;
        return playlist;
    };
    crates.forEach(crate => {
        const playlist = playlistOf(crate.name);
        try {
            library.entries[playlist.id] = readCrate(crate.buffer).map(path => ids[normalizePath(path)]).filter(id => id);
        } catch (error) {
            console.warn("Could not read the crate", crate.name, error);
        }
    });
    library.playlists.sort((a, b) => compareNames(a.name, b.name));
}

export function readSeratoLibrary(buffer, crates = []) {
    const view = new DataView(buffer);
    const tracks = [];
    readFields(view, 0, view.byteLength, (name, start, end) => {
        if (name !== "otrk") {
            return;
        }
        const track = { id: tracks.length + 1, title: "", artist: "", genre: "", bpm: 0, key: "", path: "", seconds: 0 };
        readFields(view, start, end, (field, fieldStart, fieldEnd) => {
            const text = () => readText(view, fieldStart, fieldEnd);
            switch (field) {
            case "pfil":
                track.path = trackPath(text());
                break;
            case "tsng":
                track.title = text();
                break;
            case "tart":
                track.artist = text();
                break;
            case "tgen":
                track.genre = text();
                break;
            case "tbpm":
                track.bpm = parseFloat(text()) || 0;
                break;
            case "tkey":
                track.key = text();
                break;
            case "tlen": {
                // Minutes and seconds, like 03:45.12
                const parts = text().split(":");
                track.seconds = parts.length === 2 ? Math.round(parseInt(parts[0], 10) * 60 + parseFloat(parts[1])) : 0;
                break;
            }
            }
        });
        if (track.path.length > 1) {
            if (!track.title) {
                track.title = track.path.slice(track.path.lastIndexOf("/") + 1);
            }
            tracks.push(track);
        }
    });
    tracks.sort((a, b) => a.title.localeCompare(b.title, undefined, { sensitivity: "base" }));
    const library = { tracks: tracks, playlists: [], entries: {} };
    addCrates(library, crates);
    return library;
}
