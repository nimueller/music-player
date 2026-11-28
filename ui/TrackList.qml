import QtQuick

// Search results, or the titles of a playlist
ListView {
    id: root

    // Without one, a title is followed by its radio
    property var playlistId: null

    clip: true
    spacing: 2
    currentIndex: -1
    highlightMoveDuration: 0

    // The mouse drags the tracks, not the list
    acceptedButtons: Qt.NoButton
    onModelChanged: currentIndex = -1

    SmoothScroll {
        target: root
    }

    delegate: TrackRow {
        id: row

        required property var modelData

        width: ListView.view.width - Theme.scrollBarWidth
        track: modelData
        isCurrent: modelData.id === Player.currentTrack?.id
        isSelected: ListView.isCurrentItem
        onActivated: Player.openTrack(modelData, root.playlistId)

        TrackActions {
            track: row.modelData
        }
    }
}
