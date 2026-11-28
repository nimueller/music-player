import QtQuick

// As many columns as fit
Grid {
    id: root

    property alias cards: repeater.model
    readonly property int minimumCardWidth: 140
    readonly property real cardWidth: (width - spacing * (columns - 1)) / columns

    signal opened(card: var)

    spacing: Theme.spacing
    columns: Math.max(2, Math.floor((width + spacing) / (minimumCardWidth + spacing)))

    Repeater {
        id: repeater

        delegate: CoverCard {
            required property var modelData

            width: root.cardWidth
            card: modelData
            onOpened: card => root.opened(card)
        }
    }
}
