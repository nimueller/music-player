import QtQuick

Rectangle {
    id: root

    property string icon: ""
    property int size: 36
    property bool isActive: false
    property bool isPrimary: false
    property color activeColor: Theme.accent

    signal clicked

    implicitWidth: size
    implicitHeight: size
    radius: size / 2
    opacity: enabled ? 1 : 0.4
    color: {
        if (isPrimary) {
            return mouse.containsMouse ? Theme.text : Theme.accent;
        }
        return mouse.containsMouse ? Theme.surfaceHover : "transparent";
    }

    Behavior on color {
        ColorAnimation {
            duration: Theme.animation
        }
    }

    Label {
        anchors.centerIn: parent
        text: root.icon
        font.pixelSize: root.size / 2
        color: {
            if (root.isPrimary) {
                return Theme.mantle;
            }
            return root.isActive ? root.activeColor : Theme.text;
        }
    }

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
