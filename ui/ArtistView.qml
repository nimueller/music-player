import QtQuick
import QtQuick.Layouts

// The page of the opened artist: their top songs, albums, singles and videos,
// and similar artists
ColumnLayout {
    id: root

    readonly property var page: Player.artist
    readonly property string songsId: page?.songs_id ?? ""
    readonly property string radioId: page?.radio_id ?? ""
    readonly property string name: page?.name || Player.openedArtist?.title || ""

    signal opened(card: var)
    signal closed

    spacing: Theme.spacing

    function showAllSongs(): void {
        opened({
            kind: "playlist",
            id: songsId,
            title: name,
            subtitle: "",
            thumbnail: page?.thumbnail ?? null,
            can_browse: true
        });
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.spacing

        IconButton {
            icon: Theme.iconBack
            onClicked: root.closed()
        }
        Cover {
            size: 72
            radius: size / 2
            source: root.page?.thumbnail ?? Player.openedArtist?.thumbnail ?? ""
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Label {
                Layout.fillWidth: true
                text: root.name
                font.pixelSize: 20
                font.bold: true
            }
            Label {
                Layout.fillWidth: true
                text: Player.isLoadingArtist ? "Loading…" : "Artist"
                color: Theme.subtext
            }
        }
        TabButton {
            visible: root.songsId !== ""
            text: "All songs"
            onClicked: root.showAllSongs()
        }
        IconButton {
            visible: root.radioId !== ""
            icon: Theme.iconRadio
            size: 42
            onClicked: Player.playPlaylist(root.radioId)
        }
        IconButton {
            visible: root.songsId !== ""
            icon: Theme.iconPlay
            size: 48
            isPrimary: true
            onClicked: Player.playPlaylist(root.songsId)
        }
    }

    ShelfList {
        Layout.fillWidth: true
        Layout.fillHeight: true
        shelves: root.page?.shelves ?? []
        onOpened: card => root.opened(card)
    }
}
