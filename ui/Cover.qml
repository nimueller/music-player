import QtQuick
import Quickshell.Widgets

ClippingRectangle {
    id: root

    property string source: ""
    property int size: 48

    implicitWidth: size
    implicitHeight: size
    radius: Math.min(Theme.radius, size / 6)
    color: Theme.surface

    Label {
        anchors.centerIn: parent
        visible: image.status !== Image.Ready
        text: Theme.iconMusic
        color: Theme.subtext
        font.pixelSize: root.size / 2.5
    }

    Image {
        id: image

        anchors.fill: parent
        source: root.source
        // Videos have wide pictures: only the height decides the size
        sourceSize.height: root.size * 2
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
}
