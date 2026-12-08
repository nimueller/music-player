import QtQuick
import QtQuick.Layouts

// [cover]  title / artist                  buttons or 3:34
// The buttons are the children, shown while the mouse is on the row. The row
// can be dragged to a playlist in the sidebar.
Rectangle {
    id: root

    required property var track
    property bool isCurrent: false
    property bool isSelected: false
    default property alias buttons: buttonRow.data

    signal activated

    implicitHeight: 60
    radius: Theme.radius
    color: {
        if (isCurrent || isSelected) {
            return Theme.surface;
        }
        return hover.hovered ? Qt.alpha(Theme.surface, 0.5) : "transparent";
    }

    HoverHandler {
        id: hover

        enabled: !Scrolling.isActive
    }

    DragArea {
        anchors.fill: parent
        track: root.track
        onActivated: root.activated()
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 6
        anchors.rightMargin: Theme.spacing
        spacing: Theme.spacing

        Cover {
            size: 48
            source: root.track.thumbnail ?? ""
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
            ArtistLink {
                Layout.fillWidth: true
                text: root.track.artist
                artistId: root.track.artist_id ?? ""
                color: Theme.subtext
                font.pixelSize: 12
            }
        }

        RowLayout {
            id: buttonRow

            visible: hover.hovered
            spacing: 2
        }
        Label {
            visible: !hover.hovered
            text: root.track.duration
            color: Theme.subtext
        }
    }
}
