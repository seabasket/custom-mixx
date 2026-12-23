.pragma library

// The installers read this line too. Raise it with every change that should
// reach people through Update.
const version = "0.4.4";
const repository = "seabasket/custom-mixx";

function parse(text) {
    const match = /const version = "(\d+\.\d+\.\d+)"/.exec(text);
    return match ? match[1] : "";
}

function isNewer(candidate, current) {
    const a = candidate.split(".").map(Number);
    const b = current.split(".").map(Number);
    for (let i = 0; i < 3; i++) {
        if (a[i] !== b[i]) {
            return a[i] > b[i];
        }
    }
    return false;
}
