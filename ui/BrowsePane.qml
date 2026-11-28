import QtQuick
import QtQuick.Layouts

// The search field, and below it the home page, the playlists or the search
// results. The keyboard stays in the search field: Enter searches, or plays
// the result chosen with the arrow keys.
ColumnLayout {
    id: root

    property string view: "home" // or "playlists", "playlist", "search"
    property string previousView: "home" // where the opened playlist was
    property string kind: "songs"

    readonly property string statusText: {
        switch (view) {
        case "home":
            return describe(Player.isLoadingHome, Player.shelves, "Nothing here yet");
        case "playlists":
            return describe(Player.isLoadingPlaylists, Player.playlists, "No playlists");
        case "search":
            return describe(Player.isSearching, Player.results, "Nothing found");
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

    function showPlaylist(card: var): void {
        previousView = view;
        view = "playlist";
        Player.loadPlaylist(card);
    }

    function startSearch(): void {
        if (field.text.trim() === "") {
            return;
        }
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

    function refresh(): void {
        if (view === "home") {
            Player.loadHome();
        } else {
            Player.loadPlaylists();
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
            onClicked: root.view = "home"
        }
        TabButton {
            text: "Playlists"
            isActive: root.view === "playlists"
            onClicked: root.view = "playlists"
        }
        Item {
            Layout.fillWidth: true
        }
        IconButton {
            visible: root.view === "home" || root.view === "playlists"
            icon: Theme.iconRefresh
            onClicked: root.refresh()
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
        HomeView {
            anchors.fill: parent
            visible: root.view === "home"
            onOpened: card => root.showPlaylist(card)
        }
        PlaylistsView {
            anchors.fill: parent
            visible: root.view === "playlists"
            onOpened: card => root.showPlaylist(card)
        }
        PlaylistView {
            anchors.fill: parent
            visible: root.view === "playlist"
            onClosed: root.view = root.previousView
        }
        TrackList {
            id: results

            anchors.fill: parent
            visible: root.view === "search"
            model: Player.results
        }
    }
}
