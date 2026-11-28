import QtQuick
import QtQuick.Layouts

// shuffle ⏮ ⏯ ⏭ repeat     0:42 ────── 3:34     volume
Rectangle {
    id: root

    readonly property bool hasTrack: Player.currentTrack !== null

    implicitHeight: 72
    radius: Theme.radius
    color: Theme.mantle

    function formatTime(seconds: real): string {
        const minutes = Math.floor(seconds / 60);
        const rest = Math.floor(seconds % 60);
        return minutes + ":" + String(rest).padStart(2, "0");
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.spacing * 1.5
        anchors.rightMargin: Theme.spacing * 1.5
        spacing: 8

        IconButton {
            icon: Theme.iconShuffle
            enabled: root.hasTrack
            onClicked: Player.send("shuffle")
        }
        IconButton {
            icon: Theme.iconPrevious
            size: 42
            enabled: root.hasTrack
            onClicked: Player.send("previous")
        }
        IconButton {
            icon: Player.isPaused ? Theme.iconPlay : Theme.iconPause
            size: 48
            isPrimary: true
            enabled: root.hasTrack
            onClicked: Player.send("toggle_pause")
        }
        IconButton {
            icon: Theme.iconNext
            size: 42
            enabled: root.hasTrack
            onClicked: Player.send("next")
        }
        IconButton {
            icon: Player.repeatMode === "ONE" ? Theme.iconRepeatOne : Theme.iconRepeat
            isActive: Player.repeatMode !== "NONE"
            enabled: root.hasTrack
            onClicked: Player.send("switch_repeat")
        }

        Label {
            Layout.leftMargin: Theme.spacing
            Layout.preferredWidth: 64
            horizontalAlignment: Text.AlignRight
            text: Player.isLoading ? "Loading…" : root.formatTime(Player.position)
            color: Player.isLoading ? Theme.accent : Theme.subtext
        }
        ValueBar {
            Layout.fillWidth: true
            value: Player.position
            maximum: root.hasTrack ? Player.duration : 0
            onChosen: seconds => Player.send("seek", {
                    seconds: seconds
                })
        }
        Label {
            Layout.rightMargin: Theme.spacing
            text: root.formatTime(Player.duration)
            color: Theme.subtext
        }

        Label {
            text: Theme.iconVolume
            color: Theme.subtext
            font.pixelSize: 18
        }
        ValueBar {
            Layout.preferredWidth: 110
            value: Player.volume
            maximum: 100
            onChosen: percent => Player.send("set_volume", {
                    percent: Math.round(percent)
                })
        }
    }
}
