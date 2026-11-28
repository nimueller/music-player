import QtQuick
import QtQuick.Layouts

// All playlists. Tracks can be dropped on them, and they can be dragged to
// another place, pinned and sorted.
Rectangle {
    id: root

    // How close to the edge the list scrolls while dragging, and how fast
    readonly property int scrollMargin: 56
    readonly property int scrollSpeed: 700 // pixels per second

    readonly property point dragPoint: list.mapFromItem(null, Dragging.position)
    readonly property bool isDraggedOver: Dragging.isActive && list.contains(dragPoint)
    readonly property int rowHeight: 56
    readonly property int count: PlaylistSettings.arranged.length
    readonly property real dragRow: (dragPoint.y + list.contentY) / rowHeight
    readonly property int targetIndex: isDraggedOver && dragRow < count ? Math.floor(dragRow) : -1
    readonly property bool isInsertedAfter: dragRow - targetIndex > 0.5

    signal opened(card: var)

    radius: Theme.radius
    color: Theme.mantle

    // Until YouTube Music has answered, the user's own playlists count
    function canAdd(playlist: var): bool {
        if (Player.isLoadingChoices) {
            return playlist.id.startsWith("PL");
        }
        const choice = Player.playlistChoices.find(entry => entry.id === playlist.id);
        return choice !== undefined && !choice.contains_track;
    }

    function dropTrack(track: var, playlist: var): void {
        if (canAdd(playlist)) {
            Player.addToPlaylist(track, playlist.id);
        } else {
            Player.noticeText = "Can't be added to " + playlist.title + ", or is in it already";
        }
    }

    function handleDrop(): void {
        const target = PlaylistSettings.arranged[targetIndex];
        if (target === undefined) {
            return;
        }
        if (Dragging.track !== null) {
            dropTrack(Dragging.track, target);
        } else {
            PlaylistSettings.move(Dragging.playlist.id, target.id, isInsertedAfter);
        }
    }

    function scrollDirection(): int {
        if (dragPoint.y < scrollMargin) {
            return -1;
        }
        return dragPoint.y > list.height - scrollMargin ? 1 : 0;
    }

    Connections {
        target: Dragging

        function onDropped(): void {
            root.handleDrop();
        }
    }

    FrameAnimation {
        running: root.isDraggedOver
        onTriggered: list.contentY = scroll.limit(list.contentY + root.scrollDirection() * root.scrollSpeed * frameTime)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 2

            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 8
                text: "Playlists"
                font.pixelSize: 18
                font.bold: true
            }
            IconButton {
                icon: Theme.iconSort
                isActive: sortMenu.visible
                onClicked: sortMenu.visible = !sortMenu.visible
            }
            IconButton {
                icon: Theme.iconRefresh
                onClicked: Player.loadPlaylists()
            }
        }

        Label {
            Layout.leftMargin: 8
            visible: root.count === 0
            text: Player.isLoadingPlaylists ? "Loading…" : "No playlists"
            color: Theme.subtext
        }

        // Not a ListView: that removes rows scrolled out of sight, and with the
        // dragged one, the dragging would end
        Flickable {
            id: list

            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentHeight: rows.implicitHeight
            // The mouse drags the playlists, not the list
            acceptedButtons: Qt.NoButton

            SmoothScroll {
                id: scroll

                target: list
            }

            Column {
                id: rows

                width: list.width - Theme.scrollBarWidth

                Repeater {
                    model: PlaylistSettings.arranged

                    delegate: SidebarRow {
                        required property int index

                        width: rows.width
                        height: root.rowHeight
                        isOpened: modelData.id === Player.openedPlaylist?.id
                        isTarget: index === root.targetIndex
                        isInsertedAfter: root.isInsertedAfter
                        canAdd: root.canAdd(modelData)
                        onActivated: root.opened(modelData)
                    }
                }
            }
        }

        TabButton {
            Layout.fillWidth: true
            text: Theme.iconWindow + "  Open Pear"
            enabled: Player.isPearConnected
            onClicked: Player.showPear()
        }
    }

    SortMenu {
        id: sortMenu

        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 8
        anchors.topMargin: 52
        visible: false
        onChosen: visible = false
    }
}
