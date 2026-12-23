// How many milliseconds Mixxx moves rekordbox's beats and cues of a track, the
// same way Mixxx's own rekordbox import does (src/library/rekordbox in Mixxx).
// MP3 decoders start the sound at slightly different places depending on how
// the file was made, which Mixxx tells apart like mp3guessenc does:
//   A: no Xing, Info or VBRI frame at the start
//   B: such a frame without a LAME tag, or one written by libavcodec
//   C: a LAME tag whose checksum is wrong
//   D: anything else, also a VBRI frame or an unreadable file
// The amounts depend on the decoder in the Mixxx build: Core Audio on a Mac,
// libmad on Windows and Linux.

export function mp3Case(buffer) {
    const bytes = new Uint8Array(buffer);
    let at = 0;
    // Skip an ID3v2 tag.
    if (bytes.length > 10 && bytes[0] === 0x49 && bytes[1] === 0x44 && bytes[2] === 0x33) {
        const size = (bytes[6] & 0x7f) << 21 | (bytes[7] & 0x7f) << 14 | (bytes[8] & 0x7f) << 7 | (bytes[9] & 0x7f);
        at = 10 + size + (bytes[5] & 0x10 ? 10 : 0);
    }
    // The first MPEG layer III frame header
    const end = Math.min(bytes.length - 4, at + 65536);
    for (; at < end; at++) {
        if (bytes[at] === 0xff && (bytes[at + 1] & 0xe0) === 0xe0 && (bytes[at + 1] >> 1 & 3) === 1 && (bytes[at + 2] >> 4) !== 15 && (bytes[at + 2] >> 2 & 3) !== 3) {
            break;
        }
    }
    if (at >= end) {
        return "D";
    }
    const text = (start, length) => String.fromCharCode(...bytes.subarray(start, start + length));
    if (text(at + 36, 4) === "VBRI") {
        return "D";
    }
    const mpeg1 = (bytes[at + 1] >> 3 & 3) === 3;
    const mono = (bytes[at + 3] >> 6) === 3;
    const tag = at + 4 + (mpeg1 ? (mono ? 17 : 32) : (mono ? 9 : 17));
    const tagName = text(tag, 4);
    if (tagName !== "Xing" && tagName !== "Info") {
        return "A";
    }
    const flags = bytes[tag + 7] | bytes[tag + 6] << 8;
    let offset = 8 + (flags & 1 ? 4 : 0) + (flags & 2 ? 4 : 0) + (flags & 4 ? 100 : 0);
    if (text(tag + offset, 4) === "GOGO") {
        return "B";
    }
    if (flags & 8) {
        offset += 4;
    }
    const lame = tag + offset;
    const name = text(lame, 9);
    const digit = c => c >= "0" && c <= "9";
    const isLame = name.startsWith("LAME") || (name[0] === "L" && digit(name[1]) && name[2] === "." && digit(name[3]) && digit(name[4]));
    const isLavc = name.toLowerCase().startsWith("lavc");
    if (!isLame && !isLavc) {
        return "B";
    }
    // LAME before 3.90 wrote only its name.
    if (name[1] === "A" && name[4] === "3" && name[5] === "." && digit(name[6]) && name[6] < "9" && digit(name[7]) && !digit(name[8])) {
        return "B";
    }
    if (isLavc) {
        return "B";
    }
    // The LAME tag ends with a CRC-16 of the frame up to it.
    const crcAt = lame + 36 - 2;
    if (crcAt + 2 > bytes.length) {
        return "C";
    }
    let crc = 0;
    for (let i = at; i < crcAt; i++) {
        crc ^= bytes[i];
        for (let bit = 0; bit < 8; bit++) {
            crc = crc & 1 ? (crc >>> 1) ^ 0xa001 : crc >>> 1;
        }
    }
    return crc === (bytes[crcAt] << 8 | bytes[crcAt + 1]) ? "D" : "C";
}

// The shift in milliseconds for a file, by its name and, for an MP3, its case.
export function timingOffset(fileName, mp3CaseLetter, mac) {
    const lower = fileName.toLowerCase();
    if (lower.endsWith(".mp3")) {
        return (mac ? { A: 12, B: 13, C: 26, D: 50 } : { A: 26, B: 0, C: 0, D: 26 })[mp3CaseLetter] ?? 0;
    }
    if (lower.endsWith(".m4a") && mac) {
        return 48;
    }
    return 0;
}
