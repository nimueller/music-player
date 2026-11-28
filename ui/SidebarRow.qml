import QtQuick
import QtQuick.Layouts

// A playlist in the sidebar. While a track is dragged, the playlists that it
// can't be added to are dimmed.
Item {
    id: root

    required property var modelData
    required property bool isOpened
    required property bool isTarget
    required property bool isInsertedAfter
    required property bool canAdd

    readonly property bool isPinned: PlaylistSettings.pinnedIds.includes(modelData.id)
    readonly property bool isAddTarget: isTarget && Dragging.track !== null && canAdd
    readonly property bool isMoveTarget: isTarget && Dragging.playlist !== null

    signal activated

    opacity: {
        if (Dragging.track !== null && !canAdd) {
            return 0.35;
        }
        return Dragging.playlist?.id === modelData.id ? 0.5 : 1;
    }

    Rectangle {
        anchors.fill: parent
        anchors.bottomMargin: 2
        radius: Theme.radius
        border.width: root.isAddTarget ? 2 : 0
        border.color: Theme.accent
        color: {
            if (root.isOpened || root.isAddTarget) {
                return Theme.surface;
            }
            return hover.hovered ? Qt.alpha(Theme.surface, 0.5) : "transparent";
        }
    }

    HoverHandler {
        id: hover

        enabled: !Scrolling.isActive
    }

    DragArea {
        anchors.fill: parent
        playlist: root.modelData
        onActivated: root.activated()
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        anchors.bottomMargin: 2
        spacing: 10

        Cover {
            size: 42
            source: root.modelData.thumbnail ?? ""
        }
        Label {
            Layout.fillWidth: true
            text: root.modelData.title
            color: root.isOpened ? Theme.accent : Theme.text
        }
        IconButton {
            visible: hover.hovered && !Dragging.isActive
            size: 30
            icon: Theme.iconPlay
            onClicked: Player.playPlaylist(root.modelData.id)
        }
        IconButton {
            visible: root.isPinned || (hover.hovered && !Dragging.isActive)
            size: 30
            isActive: root.isPinned
            icon: root.isPinned && hover.hovered ? Theme.iconUnpin : Theme.iconPin
            onClicked: PlaylistSettings.togglePin(root.modelData.id)
        }
    }

    // Where the dragged playlist would go
    Rectangle {
        visible: root.isMoveTarget
        width: parent.width
        height: 3
        radius: 1.5
        y: root.isInsertedAfter ? parent.height - height : 0
        color: Theme.accent
    }
}
