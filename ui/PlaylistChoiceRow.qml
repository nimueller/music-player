import QtQuick
import QtQuick.Layouts

Rectangle {
    id: root

    required property var modelData
    readonly property bool canAdd: !modelData.contains_track

    implicitHeight: 48
    radius: Theme.radius
    color: mouse.containsMouse && canAdd ? Theme.surfaceHover : Theme.surface

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: Theme.spacing

        Label {
            Layout.fillWidth: true
            text: root.modelData.title
            color: root.canAdd ? Theme.text : Theme.subtext
        }
        Label {
            text: root.canAdd ? Theme.iconAdd : Theme.iconCheck
            color: root.canAdd ? Theme.text : Theme.accent
            font.pixelSize: 18
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        enabled: root.canAdd
        cursorShape: Qt.PointingHandCursor
        onClicked: Player.addToPlaylist(Player.trackToAdd, root.modelData.id)
    }
}
