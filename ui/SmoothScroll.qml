import QtQuick
import "scroll-motion.mjs" as Motion

// Smooth scrolling and a scroll bar for a list or a Flickable: put it inside
// and set the target. The content has to leave Theme.scrollBarWidth free. Each frame moves the content a bit closer to where the wheel leads
// (scroll-motion.mjs). A MouseArea, because WheelHandler misses real wheel
// events in some windows. It takes no buttons, so clicks reach what is below.
MouseArea {
    id: root

    required property Flickable target

    // The higher, the faster the content follows
    readonly property real wheelStiffness: 22
    // A touchpad has to follow the fingers closely
    readonly property real touchpadStiffness: 45
    readonly property real touchpadFactor: 2.2

    readonly property real minimumY: target.originY
    readonly property real maximumY: minimumY + Math.max(0, target.contentHeight - target.height)

    property real targetY: 0
    property real velocity: 0
    property real stiffness: wheelStiffness

    // Not scrolled with the content
    parent: target
    anchors.fill: parent
    acceptedButtons: Qt.NoButton

    function limit(y: real): real {
        return Math.max(minimumY, Math.min(maximumY, y));
    }

    function scrollTo(y: real, newStiffness: real): void {
        targetY = Math.round(limit(y));
        stiffness = newStiffness;
        motion.running = targetY !== target.contentY;
    }

    function stop(): void {
        motion.running = false;
        velocity = 0;
    }

    // At once, for the scroll bar
    function jumpTo(y: real): void {
        stop();
        target.contentY = limit(y);
    }

    function moveOneFrame(seconds: real): void {
        // The content may have become shorter
        targetY = limit(targetY);
        const next = Motion.advance(target.contentY, velocity, targetY, seconds, stiffness);
        if (Motion.hasArrived(next.position, next.velocity, targetY)) {
            target.contentY = targetY;
            stop();
            return;
        }
        velocity = next.velocity;
        target.contentY = limit(next.position);
    }

    // Not by whether there are pixels: some mice report them, too, and would
    // scroll as little as they say.
    function isTouchpad(event: var): bool {
        return event.device?.type === PointerDevice.TouchPad && event.pixelDelta.y !== 0;
    }

    onWheel: event => {
        const currentTarget = motion.running ? targetY : target.contentY;
        if (isTouchpad(event)) {
            scrollTo(currentTarget - event.pixelDelta.y * touchpadFactor, touchpadStiffness);
        } else if (event.angleDelta.y !== 0) {
            scrollTo(Motion.wheelTarget(target.contentY, currentTarget, event.angleDelta.y), wheelStiffness);
        }
    }
    onVisibleChanged: {
        if (!visible) {
            stop();
        }
    }
    Component.onDestruction: stop()

    ScrollBar {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        scroll: root
    }

    FrameAnimation {
        id: motion

        onTriggered: root.moveOneFrame(frameTime)
        onRunningChanged: Scrolling.activeCount += running ? 1 : -1
    }
}
