import QtQuick

// The bar at the right of everything that SmoothScroll.qml scrolls. It can be
// dragged; a click beside the thumb moves it there.
Item {
    id: root

    // A SmoothScroll. Not as its type: that uses this one.
    required property var scroll

    readonly property int minimumThumbHeight: 40
    readonly property real range: scroll.maximumY - scroll.minimumY
    readonly property real visibleRatio: height / Math.max(1, height + range)
    readonly property real thumbHeight: Math.min(height, Math.max(minimumThumbHeight, height * visibleRatio))
    readonly property real thumbRange: height - thumbHeight
    readonly property real progress: range > 0 ? (scroll.target.contentY - scroll.minimumY) / range : 0

    implicitWidth: Theme.scrollBarWidth
    visible: range > 0

    function moveThumb(y: real): void {
        if (thumbRange > 0) {
            scroll.jumpTo(scroll.minimumY + y / thumbRange * range);
        }
    }

    Rectangle {
        id: thumb

        anchors.right: parent.right
        y: Math.max(0, Math.min(1, root.progress)) * root.thumbRange
        width: mouse.containsMouse || mouse.pressed ? 8 : 5
        height: root.thumbHeight
        radius: width / 2
        color: mouse.containsMouse || mouse.pressed ? Theme.accent : Theme.surfaceHover

        Behavior on width {
            NumberAnimation {
                duration: Theme.animation
            }
        }
    }

    MouseArea {
        id: mouse

        // Where on the thumb the mouse holds it
        property real grabbedAt: 0

        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        onPressed: event => {
            const isOnThumb = event.y >= thumb.y && event.y <= thumb.y + thumb.height;
            grabbedAt = isOnThumb ? event.y - thumb.y : thumb.height / 2;
            root.moveThumb(event.y - grabbedAt);
        }
        onPositionChanged: event => {
            if (pressed) {
                root.moveThumb(event.y - grabbedAt);
            }
        }
    }
}
