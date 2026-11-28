import QtQuick
import QtQuick.Layouts

// The buttons of a track that isn't in the queue
RowLayout {
    id: root

    required property var track

    spacing: 2

    IconButton {
        icon: Theme.iconAddToPlaylist
        onClicked: Player.choosePlaylistFor(root.track)
    }
    IconButton {
        icon: Theme.iconPlayNext
        onClicked: Player.send("enqueue", {
            id: root.track.id,
            play_next: true
        })
    }
    IconButton {
        icon: Theme.iconAdd
        onClicked: Player.send("enqueue", {
            id: root.track.id,
            play_next: false
        })
    }
}
