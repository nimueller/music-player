import QtQuick

// Scrolls a list or a Flickable faster than Qt does: put it inside and set the
// target. A MouseArea, because WheelHandler misses real wheel events in some
// windows. It takes no buttons, so clicks reach what is below.
MouseArea {
    id: root

    required property Flickable target

    // Pixels per notch of a mouse wheel
    readonly property int wheelStep: 220
    readonly property int notchAngle: 120
    readonly property real touchpadFactor: 1.6

    readonly property real minimumY: target.originY
    readonly property real maximumY: minimumY + Math.max(0, target.contentHeight - target.height)

    // Not scrolled with the content
    parent: target
    anchors.fill: parent
    acceptedButtons: Qt.NoButton

    function limit(y: real): real {
        return Math.max(minimumY, Math.min(maximumY, y));
    }

    // Touchpads report pixels and have to follow the fingers at once.
    function followTouchpad(pixels: real): void {
        animation.stop();
        target.contentY = limit(target.contentY - pixels * touchpadFactor);
    }

    // Further notches add to what is left of the last ones.
    function turnWheel(angle: real): void {
        const start = animation.running ? animation.to : target.contentY;
        const end = limit(start - angle / notchAngle * wheelStep);
        animation.stop();
        animation.to = end;
        animation.start();
    }

    onWheel: event => {
        if (event.pixelDelta.y !== 0) {
            followTouchpad(event.pixelDelta.y);
        } else {
            turnWheel(event.angleDelta.y);
        }
    }

    NumberAnimation {
        id: animation

        target: root.target
        property: "contentY"
        duration: 180
        easing.type: Easing.OutCubic
    }
}
