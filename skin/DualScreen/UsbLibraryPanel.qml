import QtQuick

// The library on one screen: the playlists of the USB sticks on the left, the
// songs of the selected one on the right.
Rectangle {
    id: root

    required property UsbBrowser browser
    required property string group
    required property real unit

    readonly property var columns: [
        { role: "title", label: "Title", width: 0.31 },
        { role: "artist", label: "Artist", width: 0.22 },
        { role: "bpm", label: "BPM", width: 0.1 },
        { role: "key", label: "Key", width: 0.13 },
        { role: "genre", label: "Genre", width: 0.15 },
        { role: "duration", label: "Time", width: 0.09 }
    ]
    readonly property string hint: {
        if (browser.reading) {
            return "Reading " + browser.reading;
        }
        if (browser.unreadable.length > 0) {
            return "The library on " + browser.unreadable.join(" and ") + " could not be read. Export it again.";
        }
        if (browser.unsupported.length > 0) {
            return browser.unsupported.join(" and ") + " only has rekordbox's newer Device Library Plus. Export it again with the older Device Library too.";
        }
        return "Plug in a USB stick with a rekordbox or Serato library";
    }

    color: "#0b0b0d"

    Connections {
        function onLoadPressed() {
            root.browser.load(root.group);
        }

        target: root.browser
    }

    // No playlists: say why.
    Label {
        anchors.centerIn: parent
        color: "#8a8a90"
        font.pixelSize: 22 * root.unit
        horizontalAlignment: Text.AlignHCenter
        text: root.hint
        visible: root.browser.playlists.length === 0
        width: parent.width - 80 * root.unit
        wrapMode: Text.WordWrap
    }

    ListView {
        id: playlistView

        anchors.bottom: footer.top
        anchors.left: parent.left
        anchors.top: parent.top
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        currentIndex: root.browser.playlistRow
        highlightMoveDuration: 0
        model: root.browser.playlists
        width: 270 * root.unit

        delegate: Column {
            id: entry

            required property int index
            required property var modelData
            readonly property bool selected: ListView.isCurrentItem
            readonly property bool open: root.browser.openFolders[modelData.key] ?? false

            visible: root.browser.isVisible(index, root.browser.openFolders)
            height: visible ? implicitHeight : 0
            width: ListView.view.width

            // The name of the stick, above its first entry.
            Label {
                color: "#8a8a90"
                font.pixelSize: 15 * root.unit
                height: 34 * root.unit
                leftPadding: 14 * root.unit
                text: entry.modelData.stick + "  " + entry.modelData.source
                visible: entry.modelData.all
                width: parent.width
            }
            Rectangle {
                color: !entry.selected ? "transparent" : root.browser.inTracks ? "#2a2a30" : "#f2f2f2"
                height: 36 * root.unit
                width: parent.width

                Label {
                    id: arrow

                    anchors.verticalCenter: parent.verticalCenter
                    color: name.color
                    font.pixelSize: 13 * root.unit
                    horizontalAlignment: Text.AlignHCenter
                    text: entry.open ? "\u25bc" : "\u25b6"
                    visible: entry.modelData.folder
                    width: 20 * root.unit
                    x: (10 + 18 * entry.modelData.depth) * root.unit
                }
                Label {
                    id: name

                    anchors.left: arrow.right
                    anchors.leftMargin: entry.modelData.folder ? 4 * root.unit : -arrow.width + 4 * root.unit
                    anchors.right: parent.right
                    anchors.rightMargin: 8 * root.unit
                    anchors.verticalCenter: parent.verticalCenter
                    color: entry.selected && !root.browser.inTracks ? "#0b0b0d" : "#f2f2f2"
                    font.pixelSize: 19 * root.unit
                    text: entry.modelData.name
                }
                MouseArea {
                    anchors.fill: parent

                    onClicked: {
                        root.browser.selectPlaylist(entry.index);
                        root.browser.openPlaylist();
                        if (entry.modelData.folder) {
                            root.browser.toggleFolder(entry.index);
                        }
                    }
                }
            }
        }

        // The rows are not laid out yet when the library opens.
        Component.onCompleted: Qt.callLater(() => positionViewAtIndex(currentIndex, ListView.Contain))
    }
    Rectangle {
        id: divider

        anchors.bottom: footer.top
        anchors.left: playlistView.right
        anchors.top: parent.top
        color: "#2a2a30"
        visible: root.browser.playlists.length > 0
        width: 1
    }

    Item {
        id: songs

        anchors.bottom: footer.top
        anchors.left: divider.right
        anchors.right: parent.right
        anchors.top: parent.top
        visible: root.browser.playlists.length > 0

        Row {
            id: header

            height: 34 * root.unit
            width: parent.width

            Repeater {
                model: root.columns

                Label {
                    id: columnLabel

                    required property var modelData
                    readonly property bool sorted: root.browser.sortRole === modelData.role

                    color: sorted ? "#f2f2f2" : "#8a8a90"
                    font.pixelSize: 15 * root.unit
                    height: header.height
                    leftPadding: 12 * root.unit
                    text: modelData.label + (sorted ? (root.browser.sortDescending ? " \u25bc" : " \u25b2") : "")
                    width: header.width * modelData.width

                    MouseArea {
                        anchors.fill: parent

                        onClicked: root.browser.sortBy(columnLabel.modelData.role)
                    }
                }
            }
        }
        ListView {
            id: trackView

            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: header.bottom
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            currentIndex: root.browser.trackRow
            highlightMoveDuration: 0
            model: root.browser.tracks

            delegate: Rectangle {
                id: song

                required property int index
                required property var model
                readonly property bool selected: root.browser.inTracks && ListView.isCurrentItem

                color: selected ? "#f2f2f2" : index % 2 ? "#121215" : "transparent"
                height: 36 * root.unit
                width: ListView.view.width

                Row {
                    height: parent.height
                    width: parent.width

                    Repeater {
                        model: root.columns

                        Label {
                            required property int index
                            required property var modelData

                            color: song.selected ? "#0b0b0d" : index === 0 ? "#f2f2f2" : "#b8b8be"
                            font.pixelSize: 18 * root.unit
                            height: song.height
                            leftPadding: 12 * root.unit
                            // Titles can contain what looks like HTML.
                            text: song.model[modelData.role] ?? ""
                            textFormat: Text.PlainText
                            width: song.width * modelData.width
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent

                    onClicked: {
                        root.browser.trackRow = song.index;
                        root.browser.inTracks = true;
                    }
                    onDoubleClicked: root.browser.load(root.group)
                }
            }

            Component.onCompleted: Qt.callLater(() => positionViewAtIndex(currentIndex, ListView.Contain))
        }
        Label {
            anchors.centerIn: trackView
            color: "#8a8a90"
            font.pixelSize: 20 * root.unit
            text: root.browser.playlist?.folder ? "Open this folder to see its playlists" : "No songs in this playlist"
            visible: root.browser.trackCount === 0
        }
    }
    // What happened, or a stick that is still being read next to others.
    Rectangle {
        id: footer

        readonly property string text: root.browser.message || (root.browser.playlists.length > 0 && (root.browser.reading || root.browser.unreadable.length > 0 || root.browser.unsupported.length > 0) ? root.hint : "")

        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        color: "#2a2a30"
        height: text ? 36 * root.unit : 0
        visible: text !== ""

        Label {
            anchors.fill: parent
            font.pixelSize: 17 * root.unit
            leftPadding: 14 * root.unit
            text: footer.text
        }
    }
}
