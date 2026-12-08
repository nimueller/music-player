import QtQuick

// The artist of a title: a click on the name shows their page. Of several
// artists, that is the first one's.
Label {
    id: root

    property string artistId: ""
    readonly property bool canOpen: artistId !== ""

    font.underline: canOpen && mouse.containsMouse

    MouseArea {
        id: mouse

        // Only the name, not the free space after it
        width: Math.min(root.implicitWidth, root.width)
        height: root.height
        enabled: root.canOpen
        hoverEnabled: !Scrolling.isActive
        cursorShape: Qt.PointingHandCursor
        onClicked: Player.showArtist(root.artistId, root.text)
    }
}
