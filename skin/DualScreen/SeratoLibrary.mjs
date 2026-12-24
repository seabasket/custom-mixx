// Reads the tracks of a Serato USB stick, from "_Serato_/database V2", in the
// same shape as readLibrary in RekordboxGrid.mjs. Serato keeps each path from
// the top of the drive the database is on.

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

export function readSeratoLibrary(buffer) {
    const view = new DataView(buffer);
    const tracks = [];
    readFields(view, 0, view.byteLength, (name, start, end) => {
        if (name !== "otrk") {
            return;
        }
        const track = { id: tracks.length + 1, title: "", artist: "", bpm: 0, key: "", path: "", seconds: 0 };
        readFields(view, start, end, (field, fieldStart, fieldEnd) => {
            const text = () => readText(view, fieldStart, fieldEnd);
            switch (field) {
            case "pfil":
                track.path = "/" + text().replace(/^\/+/, "");
                break;
            case "tsng":
                track.title = text();
                break;
            case "tart":
                track.artist = text();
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
    return { tracks: tracks, playlists: [], entries: {} };
}
