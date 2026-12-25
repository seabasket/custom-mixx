// Reads USB sticks without holding up the screens. Reading local files needs
// QML_XHR_ALLOW_FILE_READ, which the start scripts set.
//   { url, group, mac }: the beats, key and cues of a loaded track, and how far
//     Mixxx moves them (see Mp3Delay.mjs)
//   { kind: "probe", roots }: which of these folders hold a rekordbox or Serato library
//   { kind: "library", root, crates }: the tracks and playlists of a stick, with
//     the names of its Serato crates, because a worker cannot list a folder
import { normalizePath, readBeatNumbers, readCues, readLibrary, readTrackFiles } from "RekordboxGrid.mjs";
import { mp3Case, timingOffset } from "Mp3Delay.mjs";
import { readSeratoLibrary } from "SeratoLibrary.mjs";

// The analysis paths and keys of each stick, so that its database is read only once.
const sticks = {};
// The second one is for sticks that were formatted on a Mac.
const rekordboxDatabases = ["/PIONEER/rekordbox/export.pdb", "/.PIONEER/rekordbox/export.pdb"];
const seratoDatabase = "/_Serato_/database V2";

function readFile(url, done) {
    const request = new XMLHttpRequest();
    request.onreadystatechange = () => {
        if (request.readyState === XMLHttpRequest.DONE) {
            const buffer = request.response;
            done(buffer && buffer.byteLength > 0 ? buffer : null);
        }
    };
    request.open("GET", url);
    request.responseType = "arraybuffer";
    request.send();
}
function toUrl(root, path) {
    return root + path.split("/").map(encodeURIComponent).join("/");
}
// Calls done with the content and path of the first file that can be read.
function readFirst(root, paths, done) {
    const rest = paths.slice();
    const tryNext = () => {
        if (rest.length === 0) {
            done(null, "");
            return;
        }
        const path = rest.shift();
        readFile(toUrl(root, path), buffer => buffer ? done(buffer, path) : tryNext());
    };
    tryNext();
}
function readStick(root, done) {
    if (sticks[root]) {
        done(sticks[root]);
        return;
    }
    readFirst(root, rekordboxDatabases, buffer => {
        sticks[root] = read(readTrackFiles, buffer, null);
        done(sticks[root]);
    });
}
function read(what, buffer, empty) {
    try {
        return buffer ? what(buffer) : empty;
    } catch (error) {
        console.warn("Could not read the USB stick:", error);
        return empty;
    }
}

function readTrack(message) {
    const url = message.url;
    const answer = (beats, cues, key, shift) => WorkerScript.sendMessage({
        group: message.group,
        url: url,
        times: beats?.times ?? [],
        numbers: beats?.numbers ?? [],
        cues: cues ?? { hotCues: [], memoryCues: [], loops: [], found: false },
        key: key ?? "",
        // Seconds to add to rekordbox's times to get Mixxx's
        shift: shift ?? 0
    });
    // rekordbox puts all tracks in the folder Contents.
    const split = url.indexOf("/Contents/");
    if (split < 0) {
        answer(null, null);
        return;
    }
    const root = url.slice(0, split);
    readStick(root, tracks => {
        const track = tracks?.[normalizePath(decodeURIComponent(url.slice(split)))];
        if (!track) {
            answer(null, null);
            return;
        }
        const analysis = track.analysis;
        readFile(toUrl(root, analysis), data => {
            const beats = read(readBeatNumbers, data, null);
            // The cues with colours and comments are in the .EXT file, if there is one.
            readFile(toUrl(root, analysis.replace(/\.DAT$/i, ".EXT")), extended => {
                const extendedCues = read(readCues, extended, null);
                const cues = extendedCues?.found ? extendedCues : read(readCues, data, null);
                const fileName = decodeURIComponent(url);
                const done = letter => answer(beats, cues, track.key, -timingOffset(fileName, letter, message.mac) / 1000);
                if (!fileName.toLowerCase().endsWith(".mp3")) {
                    done("");
                    return;
                }
                readFile(url, audio => done(read(mp3Case, audio, "D")));
            });
        });
    });
}

function probe(message) {
    const found = [];
    const roots = message.roots.slice();
    const next = () => {
        if (roots.length === 0) {
            WorkerScript.sendMessage({ kind: "probe", found: found });
            return;
        }
        const root = roots.shift();
        readFirst(root, rekordboxDatabases.concat([seratoDatabase]), (buffer, path) => {
            if (buffer) {
                found.push({ root: root, format: path === seratoDatabase ? "serato" : "rekordbox" });
            } else {
                // Read the database again when a stick comes back here.
                delete sticks[root];
            }
            next();
        });
    };
    next();
}

// Calls done with the content of these crates, as { name, buffer }.
function readCrates(root, names, done) {
    const crates = [];
    const rest = names.slice();
    const next = () => {
        if (rest.length === 0) {
            done(crates);
            return;
        }
        const name = rest.shift();
        readFile(toUrl(root, "/_Serato_/Subcrates/" + name + ".crate"), buffer => {
            if (buffer) {
                crates.push({ name: name, buffer: buffer });
            }
            next();
        });
    };
    next();
}

function readStickLibrary(message) {
    const empty = { tracks: [], playlists: [], entries: {} };
    readFirst(message.root, rekordboxDatabases.concat([seratoDatabase]), (buffer, path) => {
        const serato = path === seratoDatabase;
        const answer = library => WorkerScript.sendMessage({
            kind: "library",
            root: message.root,
            format: buffer ? (serato ? "serato" : "rekordbox") : "",
            library: library
        });
        if (!serato) {
            answer(read(readLibrary, buffer, empty));
            return;
        }
        readCrates(message.root, message.crates, crates => {
            answer(read(data => readSeratoLibrary(data, crates), buffer, empty));
        });
    });
}

WorkerScript.onMessage = message => {
    switch (message.kind) {
    case "probe":
        probe(message);
        break;
    case "library":
        readStickLibrary(message);
        break;
    default:
        readTrack(message);
    }
};
