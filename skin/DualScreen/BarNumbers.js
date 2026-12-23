.pragma library

// Gives each beat its number in the bar, 1 to 4.
//   beats: when each beat is, in seconds
//   rekordbox: the times and numbers from a rekordbox stick, or empty lists
// Without those, this counts from the first beat.
function count(beats, rekordbox) {
    const numbers = beats.map(() => 0);
    const times = rekordbox.times;
    let nearest = 0;
    let known = -1;
    for (let i = 0; i < beats.length && times.length > 1; i++) {
        while (nearest + 1 < times.length && Math.abs(times[nearest + 1] - beats[i]) <= Math.abs(times[nearest] - beats[i])) {
            nearest++;
        }
        const neighbor = nearest > 0 ? nearest - 1 : 1;
        // The two can differ by some milliseconds, because of how MP3 files are read.
        if (Math.abs(times[nearest] - beats[i]) < Math.abs(times[nearest] - times[neighbor]) * 0.4) {
            numbers[i] = rekordbox.numbers[nearest];
            known = known < 0 ? i : known;
        }
    }
    if (known < 0) {
        return beats.map((_, i) => i % 4 + 1);
    }
    for (let i = known - 1; i >= 0; i--) {
        numbers[i] = numbers[i + 1] > 1 ? numbers[i + 1] - 1 : 4;
    }
    for (let i = known + 1; i < numbers.length; i++) {
        if (numbers[i] === 0) {
            numbers[i] = numbers[i - 1] % 4 + 1;
        }
    }
    return numbers;
}

// How much later the beats of Mixxx are than those of rekordbox, in seconds.
// Mixxx moves everything it imports from rekordbox by the same amount, because
// of how MP3 files are read, so cues from the stick need the same move.
// 0 if the beats do not match.
function offset(beats, rekordbox) {
    const times = rekordbox.times;
    const differences = [];
    let nearest = 0;
    for (let i = 0; i < beats.length && times.length > 1; i++) {
        while (nearest + 1 < times.length && Math.abs(times[nearest + 1] - beats[i]) <= Math.abs(times[nearest] - beats[i])) {
            nearest++;
        }
        const neighbor = nearest > 0 ? nearest - 1 : 1;
        if (Math.abs(times[nearest] - beats[i]) < Math.abs(times[nearest] - times[neighbor]) * 0.4) {
            differences.push(beats[i] - times[nearest]);
        }
    }
    if (differences.length === 0) {
        return 0;
    }
    differences.sort((a, b) => a - b);
    return differences[differences.length >> 1];
}
