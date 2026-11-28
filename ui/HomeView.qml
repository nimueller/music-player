import QtQuick

// YouTube Music's home page: the quick picks, then its mixes, radios and
// other recommendations
ListView {
    id: root

    signal opened(card: var)

    clip: true
    spacing: Theme.spacing * 2
    model: Player.shelves
    // Shelves differ a lot in height: keeping them avoids jumps
    cacheBuffer: 4000

    delegate: Column {
        id: shelf

        required property var modelData

        width: ListView.view.width
        spacing: Theme.spacing

        Label {
            width: parent.width
            text: shelf.modelData.title
            font.pixelSize: 20
            font.bold: true
        }

        Grid {
            id: songs

            readonly property real songWidth: (width - columnSpacing) / columns

            width: parent.width
            visible: shelf.modelData.tracks.length > 0
            columns: 2
            columnSpacing: 8
            rowSpacing: 2

            Repeater {
                model: shelf.modelData.tracks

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
            visible: shelf.modelData.cards.length > 0
            cards: shelf.modelData.cards
            onOpened: card => root.opened(card)
        }
    }
}
