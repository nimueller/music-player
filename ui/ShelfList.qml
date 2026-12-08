import QtQuick

// Shelves of songs and cards, e.g. YouTube Music's home page with the quick
// picks, then its mixes, radios and other recommendations. Not a ListView:
// that creates and removes the shelves while scrolling, which stutters with so
// many covers.
Flickable {
    id: root

    property alias shelves: repeater.model

    signal opened(card: var)

    clip: true
    contentHeight: column.implicitHeight
    // The mouse drags the tracks, not the page
    acceptedButtons: Qt.NoButton
    // Other shelves, e.g. of another artist, start at the top
    onShelvesChanged: contentY = 0

    SmoothScroll {
        target: root
    }

    Column {
        id: column

        width: root.width - Theme.scrollBarWidth
        spacing: Theme.spacing * 2

        Repeater {
            id: repeater

            delegate: Shelf {
                width: column.width
                onOpened: card => root.opened(card)
            }
        }
    }
}
