import QtQuick
import Qt.labs.folderlistmodel

// The names of the Serato crates in a folder. In a file of its own and loaded by
// a Loader, like VolumeList.qml.
Item {
    id: root

    property url folder
    property var names: []

    function update() {
        const found = [];
        for (let i = 0; i < files.count; i++) {
            found.push(files.get(i, "fileName").replace(/\.crate$/i, ""));
        }
        names = found;
    }

    visible: false

    FolderListModel {
        id: files

        caseSensitive: false
        folder: root.folder
        nameFilters: ["*.crate"]
        showDirs: false

        onCountChanged: root.update()
        onStatusChanged: root.update()
    }
}
