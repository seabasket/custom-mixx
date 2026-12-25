// The orders in which the browser can show songs and crates.

// A text in parts to compare, with numbers as numbers, so that 2A is before 10A.
function parts(text) {
    return text.toLowerCase().split(/(\d+)/).map((part, i) => i % 2 ? parseInt(part, 10) : part);
}
function compareParts(a, b) {
    for (let i = 0; i < a.length && i < b.length; i++) {
        const difference = i % 2 ? a[i] - b[i] : a[i].localeCompare(b[i]);
        if (difference !== 0) {
            return difference;
        }
    }
    return a.length - b.length;
}

export function compareNames(a, b) {
    return compareParts(parts(a), parts(b));
}

// Returns the tracks in the order of one of their details, such as "bpm".
// Tracks without that detail come last, and equal ones keep their order.
export function sortTracks(tracks, role, descending) {
    const rows = tracks.map((track, index) => {
        const value = track[role];
        return { track: track, index: index, value: typeof value === "string" ? parts(value) : value, empty: !value };
    });
    rows.sort((a, b) => {
        if (a.empty || b.empty) {
            return a.empty - b.empty || a.index - b.index;
        }
        const difference = Array.isArray(a.value) ? compareParts(a.value, b.value) : a.value - b.value;
        return (descending ? -difference : difference) || a.index - b.index;
    });
    return rows.map(row => row.track);
}

// What a touch on a detail does to the order { role, descending }: a second
// touch turns it around, and a third brings the list's own order back (null).
export function nextOrder(order, role) {
    if (order?.role !== role) {
        return { role: role, descending: false };
    }
    return order.descending ? null : { role: role, descending: true };
}
