import QtQuick
import QtQuick.Layouts

// title / artist          0:42 ────── 3:34          ⏮ ⏯ ⏭  Video  volume
Rectangle {
    id: root

    readonly property bool hasTrack: Player.currentTrack !== null

    implicitHeight: 76
    radius: Theme.radius
    color: Theme.mantle

    function formatTime(seconds: real): string {
        const minutes = Math.floor(seconds / 60);
        const rest = Math.floor(seconds % 60);
        return minutes + ":" + String(rest).padStart(2, "0");
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacing
        spacing: Theme.spacing

        ColumnLayout {
            Layout.preferredWidth: 220
            Layout.maximumWidth: 220
            spacing: 2

            Label {
                Layout.fillWidth: true
                text: Player.currentTrack?.title ?? "Nothing playing"
                font.bold: true
            }
            Label {
                Layout.fillWidth: true
                text: Player.isLoading ? "Loading…" : (Player.currentTrack?.artist ?? "")
                color: Theme.subtext
            }
        }

        Label {
            text: root.formatTime(Player.position)
            color: Theme.subtext
        }
        ValueBar {
            Layout.fillWidth: true
            value: Player.position
            maximum: root.hasTrack ? Player.duration : 0
            onChosen: seconds => Player.send({
                    command: "seek",
                    seconds: seconds
                })
        }
        Label {
            text: root.formatTime(Player.duration)
            color: Theme.subtext
        }

        TextButton {
            text: "⏮"
            enabled: root.hasTrack
            onClicked: Player.send({
                command: "previous"
            })
        }
        TextButton {
            text: Player.isPaused ? "▶" : "⏸"
            enabled: root.hasTrack
            onClicked: Player.send({
                command: "toggle_pause"
            })
        }
        TextButton {
            text: "⏭"
            enabled: root.hasTrack
            onClicked: Player.send({
                command: "next"
            })
        }
        TextButton {
            text: "Video"
            isActive: Player.isVideoVisible
            enabled: root.hasTrack
            onClicked: Player.send({
                command: "show_video",
                visible: !Player.isVideoVisible
            })
        }
        ValueBar {
            Layout.preferredWidth: 90
            value: Player.volume
            maximum: 100
            onChosen: percent => Player.send({
                    command: "set_volume",
                    percent: percent
                })
        }
    }
}
