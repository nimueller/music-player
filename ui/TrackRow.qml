import QtQuick
import QtQuick.Layouts

// [cover]  title / artist                      [+]  3:34
Rectangle {
    id: root

    required property var track
    property bool isCurrent: false
    property bool canEnqueue: false

    signal activated

    readonly property int coverSize: 44

    implicitHeight: coverSize + 12
    radius: Theme.radius
    color: mouse.containsMouse || isCurrent ? Theme.surface : "transparent"

    MouseArea {
        id: mouse

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activated()
    }

    // Resting on a track: it may be played next
    Timer {
        running: mouse.containsMouse
        interval: 300
        onTriggered: Player.send({
            command: "prepare",
            id: root.track.id
        })
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 6
        spacing: Theme.spacing

        Image {
            Layout.preferredWidth: root.coverSize
            Layout.preferredHeight: root.coverSize
            source: root.track.thumbnail ?? ""
            sourceSize.height: root.coverSize * 2
            fillMode: Image.PreserveAspectCrop
            clip: true
            asynchronous: true
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Label {
                Layout.fillWidth: true
                text: root.track.title
                color: root.isCurrent ? Theme.accent : Theme.text
                font.bold: true
            }
            Label {
                Layout.fillWidth: true
                text: root.track.artist
                color: Theme.subtext
                font.pixelSize: 12
            }
        }

        TextButton {
            visible: root.canEnqueue
            text: "+"
            onClicked: Player.send({
                command: "enqueue",
                track: root.track
            })
        }
        Label {
            text: root.track.duration
            color: Theme.subtext
        }
    }
}
