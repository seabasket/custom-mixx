import QtQuick
import "Version.js" as Version

// Looks up the newest version on GitHub and starts the update script that the
// installer put next to the settings folder.
QtObject {
    id: root

    readonly property string current: Version.version
    // "checking", "current", "available" or "unknown" (offline, or no access)
    property string state: "checking"
    property string latest: ""
    readonly property url script: Qt.resolvedUrl(Qt.platform.os === "windows" ? "../../../update.cmd" : "../../../update.command")

    function check() {
        state = "checking";
        const request = new XMLHttpRequest();
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE) {
                return;
            }
            latest = request.status === 200 ? Version.parse(request.responseText) : "";
            state = latest === "" ? "unknown" : Version.isNewer(latest, current) ? "available" : "current";
        };
        // The query keeps GitHub's cache from returning an old file.
        request.open("GET", `https://raw.githubusercontent.com/${Version.repository}/main/skin/DualScreen/Version.js?${Date.now()}`);
        request.send();
    }
    function update() {
        // The script waits for Mixxx to close, updates and starts it again.
        if (Qt.openUrlExternally(script)) {
            Qt.quit();
        } else {
            state = "unknown";
        }
    }

    Component.onCompleted: check()
}
