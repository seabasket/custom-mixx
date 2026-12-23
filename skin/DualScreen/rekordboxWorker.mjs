// Finds the bar numbers of a track on a rekordbox stick, without holding up
// the screens. Reading local files needs QML_XHR_ALLOW_FILE_READ, which the
// start scripts set.
import { normalizePath, readAnalysisPaths, readBeatNumbers } from "RekordboxGrid.mjs";

// The analysis paths of each stick, so that its database is read only once.
const sticks = {};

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
function readStick(root, done) {
    if (sticks[root]) {
        done(sticks[root]);
        return;
    }
    // The second one is for sticks that were formatted on a Mac.
    const databases = ["/PIONEER/rekordbox/export.pdb", "/.PIONEER/rekordbox/export.pdb"];
    const tryNext = () => {
        if (databases.length === 0) {
            done(null);
            return;
        }
        readFile(root + databases.shift(), buffer => {
            if (!buffer) {
                tryNext();
                return;
            }
            sticks[root] = readAnalysisPaths(buffer);
            done(sticks[root]);
        });
    };
    tryNext();
}

WorkerScript.onMessage = message => {
    const url = message.url;
    const answer = beats => WorkerScript.sendMessage({ group: message.group, url: url, times: beats?.times ?? [], numbers: beats?.numbers ?? [] });
    // rekordbox puts all tracks in the folder Contents.
    const split = url.indexOf("/Contents/");
    if (split < 0) {
        answer(null);
        return;
    }
    const root = url.slice(0, split);
    readStick(root, paths => {
        const analysis = paths?.[normalizePath(decodeURIComponent(url.slice(split)))];
        if (!analysis) {
            answer(null);
            return;
        }
        readFile(toUrl(root, analysis), buffer => {
            let beats = null;
            try {
                beats = buffer && readBeatNumbers(buffer);
            } catch (error) {
                console.warn("Could not read the rekordbox beat grid:", error);
            }
            answer(beats);
        });
    });
};
