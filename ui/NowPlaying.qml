import QtQuick
import QtQuick.Layouts

// The cover with title, artist and like, below it the queue or the lyrics
Rectangle {
    id: root

    property string tab: "queue"

    radius: Theme.radius
    color: Theme.mantle

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacing * 1.5
        spacing: Theme.spacing

        Cover {
            Layout.alignment: Qt.AlignHCenter
            size: Math.round(Math.min(root.width - 48, root.height * 0.4))
            radius: Theme.radius
            source: Player.currentTrack?.thumbnail ?? ""
        }

        RowLayout {
            Layout.fillWidth: true

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Label {
                    Layout.fillWidth: true
                    text: Player.currentTrack?.title ?? "Nothing playing"
                    font.pixelSize: 20
                    font.bold: true
                }
                ArtistLink {
                    Layout.fillWidth: true
                    text: Player.currentTrack?.artist ?? ""
                    artistId: Player.currentTrack?.artist_id ?? ""
                    color: Theme.subtext
                }
            }
            IconButton {
                icon: Theme.iconAddToPlaylist
                size: 42
                enabled: Player.currentTrack !== null
                onClicked: Player.choosePlaylistFor(Player.currentTrack)
            }
            IconButton {
                icon: Player.isLiked ? Theme.iconLike : Theme.iconLikeOutline
                size: 42
                isActive: Player.isLiked
                activeColor: Theme.like
                enabled: Player.currentTrack !== null
                onClicked: Player.toggleLike()
            }
        }

        RowLayout {
            spacing: 8

            TabButton {
                text: "Queue"
                isActive: root.tab === "queue"
                onClicked: root.tab = "queue"
            }
            TabButton {
                text: "Lyrics"
                isActive: root.tab === "lyrics"
                onClicked: root.tab = "lyrics"
            }
        }

        QueueList {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.tab === "queue"
        }
        LyricsView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.tab === "lyrics"
        }
    }
}
