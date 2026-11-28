import QtQuick

Flickable {
    id: root

    readonly property string currentId: Player.currentTrack?.id ?? ""

    clip: true
    contentHeight: label.implicitHeight
    onVisibleChanged: loadIfVisible()
    onCurrentIdChanged: {
        contentY = 0;
        loadIfVisible();
    }

    function loadIfVisible(): void {
        if (visible) {
            Player.loadLyrics();
        }
    }

    SmoothScroll {
        target: root
    }

    Label {
        id: label

        width: root.width - Theme.scrollBarWidth
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        lineHeight: 1.4
        font.pixelSize: 15
        color: Player.lyrics === "" ? Theme.subtext : Theme.text
        text: {
            if (Player.isLoadingLyrics) {
                return "Loading…";
            }
            return Player.lyrics === "" ? "No lyrics for this title" : Player.lyrics;
        }
    }
}
