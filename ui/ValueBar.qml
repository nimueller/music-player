import QtQuick

// A slider that reports the chosen value once the mouse is released.
Item {
    id: root

    property real value: 0
    property real maximum: 1
    readonly property real ratio: maximum > 0 ? Math.min(1, value / maximum) : 0
    readonly property real shownRatio: mouse.pressed ? mouse.ratio : ratio

    signal chosen(real value)

    implicitHeight: 20

    Rectangle {
        id: track

        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 6
        radius: 3
        color: Theme.surfaceHover

        Rectangle {
            width: parent.width * root.shownRatio
            height: parent.height
            radius: parent.radius
            color: Theme.accent
        }
    }

    MouseArea {
        id: mouse

        readonly property real ratio: Math.max(0, Math.min(1, mouseX / width))

        anchors.fill: parent
        enabled: root.maximum > 0
        cursorShape: Qt.PointingHandCursor
        onReleased: root.chosen(ratio * root.maximum)
    }
}
