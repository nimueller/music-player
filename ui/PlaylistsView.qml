import QtQuick

Flickable {
    id: root

    signal opened(card: var)

    clip: true
    contentHeight: grid.implicitHeight

    CardGrid {
        id: grid

        width: root.width
        cards: Player.playlists
        onOpened: card => root.opened(card)
    }
}
