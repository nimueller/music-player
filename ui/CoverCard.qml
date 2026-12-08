import QtQuick
import QtQuick.Layouts

// A playlist, mix, album, song or artist: the cover with a play button, and
// the title. A click shows the titles or the artist, or plays what can't be
// shown.
Item {
    id: root

    required property var card

    signal opened(card: var)

    implicitHeight: column.implicitHeight

    function play(): void {
        if (card.kind === "song") {
            Player.openTrack(card, null);
        } else {
            Player.playPlaylist(card.id);
        }
    }

    function activate(): void {
        if (card.can_browse) {
            opened(card);
        } else {
            play();
        }
    }

    HoverHandler {
        id: hover

        enabled: !Scrolling.isActive
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.activate()
    }

    ColumnLayout {
        id: column

        width: parent.width
        spacing: 4

        Cover {
            Layout.preferredWidth: root.width
            Layout.preferredHeight: root.width
            size: root.width
            radius: root.card.kind === "artist" ? root.width / 2 : Theme.radius
            source: root.card.thumbnail ?? ""

            IconButton {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 8
                visible: hover.hovered && root.card.kind !== "artist"
                icon: Theme.iconPlay
                size: 42
                isPrimary: true
                onClicked: root.play()
            }
        }
        Label {
            Layout.fillWidth: true
            text: root.card.title
            font.bold: true
        }
        Label {
            Layout.fillWidth: true
            text: root.card.subtitle
            color: Theme.subtext
            font.pixelSize: 12
        }
    }
}
