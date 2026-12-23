.pragma library

// One colour per deck, used everywhere that deck appears.
const byGroup = {
    "[Channel1]": "#3aa0ff",
    "[Channel2]": "#ff8a2a",
    "[Channel3]": "#35d0a5",
    "[Channel4]": "#e35fd0"
};

function forGroup(group) {
    return byGroup[group];
}

function number(group) {
    return group.charAt(8);
}

function time(seconds) {
    if (!Number.isFinite(seconds)) {
        return "--:--";
    }
    const whole = Math.max(0, Math.floor(seconds));
    const rest = whole % 60;
    return Math.floor(whole / 60) + ":" + (rest < 10 ? "0" : "") + rest;
}
