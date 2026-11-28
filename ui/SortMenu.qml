import QtQuick
import "playlist-order.mjs" as Order

Rectangle {
    id: root

    readonly property var choices: {
        const entries = [
            {
                sort: Order.ALPHABETICAL,
                text: "Alphabetical"
            },
            {
                sort: Order.CUSTOM,
                text: "Custom (drag them)"
            }
        ];
        // YouTube Music may not tell this order
        if (Player.newestPlaylistIds.length > 0) {
            entries.splice(1, 0, {
                sort: Order.NEWEST,
                text: "Recently added"
            });
        }
        return entries;
    }

    signal chosen

    implicitWidth: 210
    implicitHeight: column.implicitHeight + 12
    radius: Theme.radius
    color: Theme.surface
    border.width: 1
    border.color: Theme.surfaceHover

    Column {
        id: column

        anchors.centerIn: parent
        width: parent.width - 12

        Repeater {
            model: root.choices

            delegate: Rectangle {
                id: entry

                required property var modelData

                width: column.width
                height: 36
                radius: Theme.radius
                color: mouse.containsMouse ? Theme.surfaceHover : "transparent"

                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.modelData.text
                    color: entry.modelData.sort === PlaylistSettings.sort ? Theme.accent : Theme.text
                }
                MouseArea {
                    id: mouse

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        PlaylistSettings.chooseSort(entry.modelData.sort);
                        root.chosen();
                    }
                }
            }
        }
    }
}
