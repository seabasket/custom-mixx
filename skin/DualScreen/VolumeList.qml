import QtQuick
import Qt.labs.folderlistmodel

// The folders in a folder, such as the drives in /Volumes on a Mac. This is in
// a file of its own and loaded by a Loader, so that the screens still work if
// Mixxx comes without the folder list.
Item {
    id: root

    property url folder
    property var urls: []

    function update() {
        const found = [];
        for (let i = 0; i < folders.count; i++) {
            found.push(folders.get(i, "fileUrl").toString());
        }
        urls = found;
    }

    visible: false

    FolderListModel {
        id: folders

        folder: root.folder
        showDotAndDotDot: false
        showFiles: false
        showHidden: false

        onCountChanged: root.update()
        onStatusChanged: root.update()
    }
}
