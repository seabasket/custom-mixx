.pragma library

// Works out how to turn the beat grid that Mixxx analyzed into the one that
// rekordbox saved on the stick, with Mixxx's own controls for adjusting a grid.
// Mixxx has no way for a skin to set a grid directly.

// Mixxx's beats_translate_move moves the grid by 5 ms for each step.
const moveStep = 0.005;
// beats_adjust_faster and beats_adjust_slower change the tempo by 0.01 BPM.
const bpmStep = 0.01;
// Mixxx's controls that multiply the tempo, by how much
const multipliers = [
    { factor: 2, key: "beats_set_double" },
    { factor: 0.5, key: "beats_set_halve" },
    { factor: 1.5, key: "beats_set_threehalves" },
    { factor: 2 / 3, key: "beats_set_twothirds" },
    { factor: 0.75, key: "beats_set_threefourths" },
    { factor: 4 / 3, key: "beats_set_fourthirds" }
];

// The straight line through the beats: the time of beat 0 and the time
// between beats, and how far the furthest beat is from it.
function fit(times) {
    const count = times.length;
    let sumX = 0;
    let sumY = 0;
    let sumXY = 0;
    let sumXX = 0;
    for (let i = 0; i < count; i++) {
        sumX += i;
        sumY += times[i];
        sumXY += i * times[i];
        sumXX += i * i;
    }
    const period = (count * sumXY - sumX * sumY) / (count * sumXX - sumX * sumX);
    const first = (sumY - period * sumX) / count;
    let error = 0;
    for (let i = 0; i < count; i++) {
        error = Math.max(error, Math.abs(times[i] - first - i * period));
    }
    return { first: first, period: period, error: error };
}

function median(values) {
    const sorted = values.slice().sort((a, b) => a - b);
    return sorted.length > 0 ? sorted[sorted.length >> 1] : 0;
}

// What to do next, as { action, key, steps }:
//   wait: Mixxx has no beats yet
//   variable: rekordbox's tempo changes within the track, which Mixxx's
//     controls cannot follow
//   done: the grids match
//   press: press the control key the number of times in steps; a negative
//     number of steps for the knob beats_translate_move
// mixxx: the times of Mixxx's beats; rekordbox: rekordbox's, already moved as
// Mixxx would move them.
function plan(mixxx, rekordbox) {
    if (rekordbox.length < 2) {
        return { action: "none" };
    }
    const target = fit(rekordbox);
    // rekordbox saves times in whole milliseconds.
    if (target.error > 0.004) {
        return { action: "variable" };
    }
    if (mixxx.length < 2) {
        return { action: "wait" };
    }
    const current = fit(mixxx);
    // rekordbox's tempo has two decimals.
    const targetBpm = Math.round(6000 / target.period) / 100;
    const currentBpm = 60 / current.period;
    const ratio = targetBpm / currentBpm;
    if (Math.abs(ratio - 1) > 0.03) {
        const multiplier = multipliers.find(candidate => Math.abs(ratio / candidate.factor - 1) < 0.03);
        if (multiplier) {
            return { action: "press", key: multiplier.key, steps: 1 };
        }
    }
    const bpmSteps = Math.round((targetBpm - currentBpm) / bpmStep);
    if (Math.abs(targetBpm - currentBpm) > 0.002 && bpmSteps !== 0) {
        return { action: "press", key: bpmSteps > 0 ? "beats_adjust_faster" : "beats_adjust_slower", steps: Math.min(Math.abs(bpmSteps), 1000) };
    }
    // How much later Mixxx's beats are than rekordbox's
    const period = target.period;
    const late = median(mixxx.map(time => {
        const difference = (time - target.first) % period;
        const wrapped = difference < 0 ? difference + period : difference;
        return wrapped > period / 2 ? wrapped - period : wrapped;
    }));
    const moves = Math.round(-late / moveStep);
    if (moves !== 0) {
        return { action: "move", key: "beats_translate_move", steps: moves };
    }
    return { action: "done" };
}
