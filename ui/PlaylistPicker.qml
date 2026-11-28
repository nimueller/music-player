import QtQuick
import QtQuick.Layouts

// Over the whole window: one click adds the track to a playlist.
Rectangle {
    id: root

    color: Qt.alpha(Theme.mantle, 0.7)

    // Also keeps the clicks from what is below
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onClicked: Player.trackToAdd = null
        onWheel: event => event.accepted = true
    }

    Rectangle {
        anchors.centerIn: parent
        width: 420
        height: Math.min(560, root.height - 80)
        radius: Theme.radius
        color: Theme.base
        border.width: 1
        border.color: Theme.surfaceHover

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.spacing * 1.5
            spacing: Theme.spacing

            RowLayout {
                Layout.fillWidth: true

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Label {
                        Layout.fillWidth: true
                        text: "Add to a playlist"
                        font.pixelSize: 18
                        font.bold: true
                    }
                    Label {
                        Layout.fillWidth: true
                        text: Player.trackToAdd?.title ?? ""
                        color: Theme.subtext
                    }
                }
                IconButton {
                    icon: Theme.iconRemove
                    onClicked: Player.trackToAdd = null
                }
            }

            Label {
                Layout.fillWidth: true
                visible: Player.playlistChoices.length === 0
                text: Player.isLoadingChoices ? "Loading…" : "No playlists to add to"
                color: Theme.subtext
            }
            Label {
                Layout.fillWidth: true
                visible: text !== ""
                text: Player.errorText
                wrapMode: Text.Wrap
                color: Theme.error
            }

            ListView {
                id: list

                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: Player.playlistChoices

                SmoothScroll {
                    target: list
                }

                delegate: PlaylistChoiceRow {
                    width: ListView.view.width - Theme.scrollBarWidth
                }
            }
        }
    }
}
