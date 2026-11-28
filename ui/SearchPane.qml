import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root

    property string kind: "songs"

    spacing: Theme.spacing

    function chooseKind(newKind: string): void {
        kind = newKind;
        Player.search(input.text, kind);
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 36
            radius: Theme.radius
            color: Theme.surface

            TextInput {
                id: input

                anchors.fill: parent
                anchors.leftMargin: Theme.spacing
                anchors.rightMargin: Theme.spacing
                verticalAlignment: TextInput.AlignVCenter
                clip: true
                focus: true
                color: Theme.text
                font.family: Theme.font
                font.pixelSize: 14
                onAccepted: Player.search(text, root.kind)
            }
            Label {
                anchors.left: input.left
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === ""
                text: "Search YouTube Music"
                color: Theme.subtext
            }
        }
        TextButton {
            text: "Songs"
            isActive: root.kind === "songs"
            onClicked: root.chooseKind("songs")
        }
        TextButton {
            text: "Videos"
            isActive: root.kind === "videos"
            onClicked: root.chooseKind("videos")
        }
    }

    Label {
        visible: Player.isSearching
        text: "Searching…"
        color: Theme.subtext
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 2
        model: Player.results

        delegate: TrackRow {
            required property var modelData

            width: ListView.view.width
            track: modelData
            canEnqueue: true
            onActivated: Player.send({
                command: "play",
                track: modelData
            })
        }
    }
}
