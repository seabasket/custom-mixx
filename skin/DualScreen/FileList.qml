import QtQuick
import Qt.labs.folderlistmodel

// The folders and audio files in a folder, for browsing a stick's files. In a
// file of its own and loaded by a Loader, like VolumeList.qml.
Item {
    id: root

    property url folder
    // { name, url, folder }, folders first
    property var entries: []
    property bool ready: false

    function update() {
        const found = [];
        for (let i = 0; i < files.count; i++) {
            found.push({ name: files.get(i, "fileName"), url: files.get(i, "fileUrl").toString(), folder: files.get(i, "fileIsDir") });
        }
        entries = found;
        ready = files.status === FolderListModel.Ready;
    }

    visible: false

    FolderListModel {
        id: files

        caseSensitive: false
        folder: root.folder
        nameFilters: ["*.mp3", "*.m4a", "*.aac", "*.wav", "*.aif", "*.aiff", "*.flac", "*.ogg", "*.opus", "*.alac"]
        showDirsFirst: true
        showDotAndDotDot: false
        showHidden: false

        onCountChanged: root.update()
        onStatusChanged: root.update()
    }
}
