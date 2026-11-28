import QtQuick
import QtQuick.Layouts

// The titles of the opened playlist
ColumnLayout {
    id: root

    // YouTube Music's name for the radio of a playlist
    readonly property string radioPrefix: "RDAMPL"
    readonly property string playlistId: Player.openedPlaylist?.id ?? ""

    signal closed

    spacing: Theme.spacing

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.spacing

        IconButton {
            icon: Theme.iconBack
            onClicked: root.closed()
        }
        Cover {
            size: 72
            source: Player.openedPlaylist?.thumbnail ?? ""
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Label {
                Layout.fillWidth: true
                text: Player.openedPlaylist?.title ?? ""
                font.pixelSize: 20
                font.bold: true
            }
            Label {
                Layout.fillWidth: true
                text: Player.isLoadingPlaylist ? "Loading…" : Player.playlistTracks.length + " titles"
                color: Theme.subtext
            }
        }
        IconButton {
            icon: Theme.iconRadio
            size: 42
            onClicked: Player.playPlaylist(root.radioPrefix + root.playlistId)
        }
        IconButton {
            icon: Theme.iconPlay
            size: 48
            isPrimary: true
            onClicked: Player.playPlaylist(root.playlistId)
        }
    }

    TrackList {
        Layout.fillWidth: true
        Layout.fillHeight: true
        model: Player.playlistTracks
        playlistId: root.playlistId
    }
}
