import QtQuick

// A click, or dragging the track or the playlist
MouseArea {
    id: root

    property var track: null
    property var playlist: null
    property point pressedAt
    property bool isDragging: false
    // A click follows when the button is released over the same row
    property bool wasDragged: false

    signal activated

    cursorShape: isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
    preventStealing: true

    function isFarEnough(x: real, y: real): bool {
        const distance = Math.abs(x - pressedAt.x) + Math.abs(y - pressedAt.y);
        return distance >= Application.styleHints.startDragDistance;
    }

    function startDragging(): void {
        isDragging = true;
        wasDragged = true;
        if (track !== null) {
            Dragging.startTrack(track);
        } else {
            Dragging.startPlaylist(playlist);
        }
    }

    function cancelDragging(): void {
        if (isDragging) {
            isDragging = false;
            Dragging.cancel();
        }
    }

    onPressed: event => {
        pressedAt = Qt.point(event.x, event.y);
        wasDragged = false;
    }
    onPositionChanged: event => {
        if (!isDragging && !isFarEnough(event.x, event.y)) {
            return;
        }
        Dragging.position = mapToItem(null, event.x, event.y);
        if (!isDragging) {
            startDragging();
        }
    }
    onReleased: {
        if (isDragging) {
            isDragging = false;
            Dragging.drop();
        }
    }
    onClicked: {
        if (!wasDragged) {
            activated();
        }
    }
    onCanceled: cancelDragging()
    // The row disappears when its list changes
    Component.onDestruction: cancelDragging()
}
