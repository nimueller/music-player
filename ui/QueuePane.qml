import QtQuick
import QtQuick.Layouts

ColumnLayout {
    spacing: Theme.spacing

    Label {
        Layout.preferredHeight: 36
        verticalAlignment: Text.AlignVCenter
        text: "Queue"
        font.pixelSize: 18
        font.bold: true
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 2
        model: Player.queue
        currentIndex: Player.currentIndex
        highlightMoveDuration: 0

        delegate: TrackRow {
            required property var modelData
            required property int index

            width: ListView.view.width
            track: modelData
            isCurrent: index === Player.currentIndex
            onActivated: Player.send({
                command: "jump",
                index: index
            })
        }
    }
}
