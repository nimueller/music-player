import QtQuick

Rectangle {
    id: root

    property string text: ""
    property bool isActive: false

    signal clicked

    implicitWidth: label.implicitWidth + 28
    implicitHeight: 36
    radius: height / 2
    opacity: enabled ? 1 : 0.4
    color: {
        if (isActive) {
            return Theme.accent;
        }
        return mouse.containsMouse ? Theme.surfaceHover : Theme.surface;
    }

    Behavior on color {
        ColorAnimation {
            duration: Theme.animation
        }
    }

    Label {
        id: label

        anchors.centerIn: parent
        text: root.text
        font.bold: root.isActive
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
