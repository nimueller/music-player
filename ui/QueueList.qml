import QtQuick

ListView {
    id: root

    clip: true
    spacing: 2
    model: Player.queue
    currentIndex: Player.currentIndex
    highlightMoveDuration: 0

    // The mouse drags the tracks, not the list
    acceptedButtons: Qt.NoButton

    function moveTrack(from: int, to: int): void {
        Player.send("move", {
            from: from,
            to: to
        });
    }

    SmoothScroll {
        target: root
    }

    delegate: TrackRow {
        id: row

        required property var modelData
        required property int index

        width: ListView.view.width - Theme.scrollBarWidth
        track: modelData
        isCurrent: index === Player.currentIndex
        onActivated: Player.send("jump", {
            index: index
        })

        IconButton {
            icon: Theme.iconAddToPlaylist
            size: 30
            onClicked: Player.choosePlaylistFor(row.modelData)
        }
        IconButton {
            icon: Theme.iconUp
            size: 30
            enabled: row.index > 0
            onClicked: root.moveTrack(row.index, row.index - 1)
        }
        IconButton {
            icon: Theme.iconDown
            size: 30
            enabled: row.index < root.count - 1
            onClicked: root.moveTrack(row.index, row.index + 1)
        }
        IconButton {
            icon: Theme.iconRemove
            size: 30
            enabled: !row.isCurrent
            onClicked: Player.send("remove", {
                index: row.index
            })
        }
    }
}
