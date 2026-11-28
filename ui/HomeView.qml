import QtQuick

// YouTube Music's home page: the quick picks, then its mixes, radios and
// other recommendations. Not a ListView: that creates and removes the shelves
// while scrolling, which stutters with so many covers.
Flickable {
    id: root

    signal opened(card: var)

    clip: true
    contentHeight: column.implicitHeight
    // The mouse drags the tracks, not the page
    acceptedButtons: Qt.NoButton

    SmoothScroll {
        target: root
    }

    Column {
        id: column

        width: root.width - Theme.scrollBarWidth
        spacing: Theme.spacing * 2

        Repeater {
            model: Player.shelves

            delegate: HomeShelf {
                width: column.width
                onOpened: card => root.opened(card)
            }
        }
    }
}
