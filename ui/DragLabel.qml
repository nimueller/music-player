import QtQuick
import QtQuick.Layouts

// Follows the mouse and shows what is being dragged
Rectangle {
    id: root

    readonly property var item: Dragging.track ?? Dragging.playlist
    readonly property int mouseDistance: 14

    x: Dragging.position.x + mouseDistance
    y: Dragging.position.y + mouseDistance
    width: 240
    height: 52
    visible: Dragging.isActive
    radius: Theme.radius
    color: Theme.surfaceHover
    border.width: 1
    border.color: Theme.accent
    opacity: 0.95

    RowLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: 10

        Cover {
            size: 40
            source: root.item?.thumbnail ?? ""
        }
        Label {
            Layout.fillWidth: true
            text: root.item?.title ?? ""
            font.bold: true
        }
    }
}
