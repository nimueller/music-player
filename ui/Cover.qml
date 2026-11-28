import QtQuick
import Quickshell.Widgets
import "cover-source.mjs" as CoverSource

ClippingRectangle {
    id: root

    property string source: ""
    property int size: 48
    readonly property int loadedSize: CoverSource.loadedSize(size * Screen.devicePixelRatio)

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
        // Without a size, the layout isn't done: it would load another one first
        source: root.size > 0 ? CoverSource.scaledUrl(root.source, root.loadedSize) : ""
        // Videos have wide pictures: only the height decides the size
        sourceSize.height: root.loadedSize
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }
}
