// Writes an imitation of a USB stick with a rekordbox and a Serato library, but
// without the music files: node tests/make-stick.mjs FOLDER
import { writeStick } from "./fake-rekordbox-stick.mjs";
import { writeSeratoStick } from "./fake-serato-stick.mjs";

const beats = Array.from({ length: 40 }, (_, i) => ({ time: i * 0.5, number: i % 4 + 1 }));
const tracks = ["Night Drive", "Low End", "Second Sun"].map(title => ({
    file: `/Contents/Nora Vale/${title}.mp3`,
    title,
    artist: "Nora Vale",
    album: "Imitation",
    genre: "House",
    key: "Am",
    bpm: 120,
    duration: 20,
    comment: "",
    beats,
    hotCues: [{ time: 2, number: 1 }],
}));

writeStick(process.argv[2], tracks, [
    { name: "Warm up", tracks: [2, 0] },
    { name: "Clubs", playlists: [{ name: "Peak time", tracks: [1] }] },
]);
writeSeratoStick(process.argv[2], tracks, [{ name: "Deep vol. 1", tracks: [0] }, { name: "Deep vol. 2", tracks: [1, 2] }]);
