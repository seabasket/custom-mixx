// Writes the parts of a Serato stick that Mixxx reads: the list of all tracks
// and the crates.
import fs from "node:fs";

function wide(value) {
    return Buffer.from(value, "utf16le").swap16();
}
function field(name, content) {
    const header = Buffer.alloc(8);
    header.write(name, "latin1");
    header.writeUInt32BE(content.length, 4);
    return Buffer.concat([header, content]);
}
function trackFields(track) {
    const minutes = `${Math.floor(track.duration / 60)}:${String(track.duration % 60).padStart(2, "0")}.00`;
    const values = {
        ttyp: "mp3",
        // Without the slash in front
        pfil: track.file.slice(1),
        tsng: track.title,
        tart: track.artist,
        talb: track.album,
        tgen: track.genre,
        tlen: minutes,
        tbpm: track.bpm?.toFixed(2),
        tkey: track.key,
    };
    return Buffer.concat(Object.entries(values).filter(([, value]) => value).map(([name, value]) => field(name, wide(value))));
}
// Tracks: { file, title, artist, album, genre, key, bpm, duration }.
// Crates: { name, tracks } with positions in the list of tracks. "A%%B" is the
// crate B inside A.
export function writeSeratoStick(root, tracks, crates) {
    fs.mkdirSync(`${root}/_Serato_/Subcrates`, { recursive: true });
    fs.writeFileSync(`${root}/_Serato_/database V2`, Buffer.concat([
        field("vrsn", wide("2.0/Serato Scratch LIVE Database")),
        ...tracks.map(track => field("otrk", trackFields(track))),
    ]));
    crates.forEach(crate => fs.writeFileSync(`${root}/_Serato_/Subcrates/${crate.name}.crate`, Buffer.concat([
        field("vrsn", wide("1.0/Serato ScratchLive Crate")),
        ...crate.tracks.map(i => field("otrk", field("ptrk", wide(tracks[i].file.slice(1))))),
    ])));
}
