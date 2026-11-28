import QtQuick

// Says for a moment what was done
Rectangle {
    implicitWidth: label.implicitWidth + 32
    implicitHeight: 40
    radius: height / 2
    visible: opacity > 0
    opacity: Player.noticeText === "" ? 0 : 1
    color: Theme.accent

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animation
        }
    }

    Label {
        id: label

        anchors.centerIn: parent
        text: Player.noticeText
        color: Theme.mantle
        font.bold: true
    }
}
