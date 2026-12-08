import QtQuick
import QtQuick.Layouts

// The search field, and below it the home page, a playlist, an artist or the
// search results. The keyboard stays in the search field: Enter searches, or plays
// the result chosen with the arrow keys.
ColumnLayout {
    id: root

    property string view: "home" // or "playlist", "artist", "search"
    // Where the back button returns to: the views with what they showed
    property var history: []
    property string kind: "songs"

    readonly property string statusText: {
        switch (view) {
        case "home":
            return describe(Player.isLoadingHome, Player.shelves, "Nothing here yet");
        case "search":
            return describe(Player.isSearching, Player.results, "Nothing found");
        case "artist":
            return describe(Player.isLoadingArtist, Player.artist?.shelves ?? [], "Nothing here");
        default:
            return "";
        }
    }

    spacing: Theme.spacing

    function describe(isLoading: bool, entries: var, emptyText: string): string {
        if (entries.length > 0) {
            return "";
        }
        return isLoading ? "Loading…" : emptyText;
    }

    function focusSearch(): void {
        field.focusInput();
    }

    function shownCard(): var {
        switch (view) {
        case "playlist":
            return Player.openedPlaylist;
        case "artist":
            return Player.openedArtist;
        default:
            return null;
        }
    }

    function load(newView: string, card: var): void {
        if (newView === "artist") {
            Player.loadArtist(card);
        } else {
            Player.loadPlaylist(card);
        }
    }

    // A playlist or an artist. What is shown already isn't loaded again.
    function open(card: var): void {
        const newView = card.kind === "artist" ? "artist" : "playlist";
        const current = shownCard();
        if (newView === view && card.id === current?.id) {
            return;
        }
        history = history.concat([
            {
                view: view,
                card: current
            }
        ]);
        view = newView;
        load(newView, card);
    }

    // The playlist or artist is loaded again if another one was opened since.
    function back(): void {
        const entry = history[history.length - 1];
        if (entry === undefined) {
            showHome();
            return;
        }
        history = history.slice(0, -1);
        view = entry.view;
        if (entry.card !== null && entry.card.id !== shownCard()?.id) {
            load(entry.view, entry.card);
        }
    }

    function showHome(): void {
        history = [];
        view = "home";
    }

    function startSearch(): void {
        if (field.text.trim() === "") {
            return;
        }
        history = [];
        view = "search";
        results.currentIndex = -1;
        Player.search(field.text, kind);
    }

    function chooseKind(newKind: string): void {
        kind = newKind;
        startSearch();
    }

    function accept(): void {
        const track = Player.results[results.currentIndex];
        if (view !== "search" || track === undefined) {
            startSearch();
            return;
        }
        Player.openTrack(track, null);
    }

    Connections {
        target: Player

        function onArtistRequested(card: var): void {
            root.open(card);
        }
    }

    SearchField {
        id: field

        Layout.fillWidth: true
        onEdited: results.currentIndex = -1
        onAccepted: root.accept()
        onDownPressed: results.incrementCurrentIndex()
        onUpPressed: results.decrementCurrentIndex()
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        TabButton {
            text: "Home"
            isActive: root.view === "home"
            onClicked: root.showHome()
        }
        Item {
            Layout.fillWidth: true
        }
        IconButton {
            visible: root.view === "home"
            icon: Theme.iconRefresh
            onClicked: Player.loadHome()
        }
        TabButton {
            visible: root.view === "search"
            text: "Songs"
            isActive: root.kind === "songs"
            onClicked: root.chooseKind("songs")
        }
        TabButton {
            visible: root.view === "search"
            text: "Videos"
            isActive: root.kind === "videos"
            onClicked: root.chooseKind("videos")
        }
    }

    Item {
        Layout.fillWidth: true
        Layout.fillHeight: true

        Label {
            anchors.centerIn: parent
            text: root.statusText
            color: Theme.subtext
            font.pixelSize: 16
        }
        ShelfList {
            anchors.fill: parent
            visible: root.view === "home"
            shelves: Player.shelves
            onOpened: card => root.open(card)
        }
        PlaylistView {
            anchors.fill: parent
            visible: root.view === "playlist"
            onClosed: root.back()
        }
        ArtistView {
            anchors.fill: parent
            visible: root.view === "artist"
            onOpened: card => root.open(card)
            onClosed: root.back()
        }
        TrackList {
            id: results

            anchors.fill: parent
            visible: root.view === "search"
            model: Player.results
        }
    }
}
