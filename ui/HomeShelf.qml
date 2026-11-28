import QtQuick

// A title with songs in two columns or cards
Column {
    id: root

    required property var modelData

    signal opened(card: var)

    spacing: Theme.spacing

    Label {
        width: parent.width
        text: root.modelData.title
        font.pixelSize: 20
        font.bold: true
    }

    Grid {
        id: songs

        readonly property real songWidth: (width - columnSpacing) / columns

        width: parent.width
        visible: root.modelData.tracks.length > 0
        columns: 2
        columnSpacing: 8
        rowSpacing: 2

        Repeater {
            model: root.modelData.tracks

            delegate: TrackRow {
                id: row

                required property var modelData

                width: songs.songWidth
                track: modelData
                isCurrent: modelData.id === Player.currentTrack?.id
                onActivated: Player.openTrack(modelData, null)

                TrackActions {
                    track: row.modelData
                }
            }
        }
    }

    CardGrid {
        width: parent.width
        visible: root.modelData.cards.length > 0
        cards: root.modelData.cards
        onOpened: card => root.opened(card)
    }
}
