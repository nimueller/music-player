import QtQuick

Rectangle {
    id: root

    property string text: ""
    property bool isActive: false

    signal clicked

    implicitWidth: label.implicitWidth + 24
    implicitHeight: 36
    radius: Theme.radius
    opacity: enabled ? 1 : 0.4
    color: {
        if (isActive) {
            return Theme.accent;
        }
        return mouse.containsMouse ? Theme.surfaceHover : Theme.surface;
    }

    Label {
        id: label

        anchors.centerIn: parent
        text: root.text
        color: root.isActive ? Theme.mantle : Theme.text
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
