import QtQuick
import QtQuick.Layouts

// The keyboard stays in the search field: Enter searches, or plays the result
// chosen with the arrow keys.
ColumnLayout {
    id: root

    property string kind: "songs"

    spacing: Theme.spacing

    function focusSearch(): void {
        input.forceActiveFocus();
        input.selectAll();
    }

    function chooseKind(newKind: string): void {
        kind = newKind;
        startSearch();
    }

    function startSearch(): void {
        list.currentIndex = -1;
        Player.search(input.text, kind);
    }

    function accept(): void {
        const track = Player.results[list.currentIndex];
        if (track === undefined) {
            startSearch();
            return;
        }
        Player.send("open", {
            id: track.id
        });
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 40
            radius: height / 2
            color: Theme.surface
            border.width: input.activeFocus ? 1 : 0
            border.color: Theme.accent

            Label {
                id: searchIcon

                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: Theme.iconSearch
                color: Theme.subtext
                font.pixelSize: 18
            }
            TextInput {
                id: input

                anchors.left: searchIcon.right
                anchors.right: parent.right
                anchors.leftMargin: 10
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                focus: true
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: Theme.mantle
                font.family: Theme.font
                font.pixelSize: 14
                onTextEdited: list.currentIndex = -1
                onAccepted: root.accept()
                Keys.onDownPressed: list.incrementCurrentIndex()
                Keys.onUpPressed: list.decrementCurrentIndex()
                Keys.onEscapePressed: focus = false
            }
            Label {
                anchors.left: input.left
                anchors.verticalCenter: parent.verticalCenter
                visible: input.text === ""
                text: "Search YouTube Music"
                color: Theme.subtext
            }
        }
        TabButton {
            text: "Songs"
            isActive: root.kind === "songs"
            onClicked: root.chooseKind("songs")
        }
        TabButton {
            text: "Videos"
            isActive: root.kind === "videos"
            onClicked: root.chooseKind("videos")
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        Label {
            anchors.centerIn: parent
            visible: list.count === 0 || Player.isSearching
            text: Player.isSearching ? "Searching…" : "What do you want to hear?"
            color: Theme.subtext
            font.pixelSize: 16
        }

        ListView {
            id: list

            anchors.fill: parent
            visible: !Player.isSearching
            clip: true
            spacing: 2
            currentIndex: -1
            highlightMoveDuration: 0
            model: Player.results
            onModelChanged: currentIndex = -1

            delegate: TrackRow {
                id: row

                required property var modelData
                required property int index

                width: ListView.view.width
                track: modelData
                isCurrent: modelData.id === Player.currentTrack?.id
                isSelected: ListView.isCurrentItem
                onActivated: Player.send("open", {
                    id: modelData.id
                })

                IconButton {
                    icon: Theme.iconPlayNext
                    onClicked: Player.send("enqueue", {
                        id: row.modelData.id,
                        play_next: true
                    })
                }
                IconButton {
                    icon: Theme.iconAdd
                    onClicked: Player.send("enqueue", {
                        id: row.modelData.id,
                        play_next: false
                    })
                }
            }
        }
    }
}
