pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

// The connection to the daemon (src/protocol.rs describes the messages).
Singleton {
    id: root

    readonly property bool isDaemonConnected: socket.connected
    // Its dashes and underscores differ between its packages
    readonly property string pearClass: "^com.github.th.ch.youtube.music$"
    property bool isPearConnected: false
    property var queue: []
    property int currentIndex: -1
    readonly property var currentTrack: queue[currentIndex] ?? null
    property bool isPaused: true
    property bool isLoading: false
    property bool isLiked: false
    property string repeatMode: "NONE"
    property real duration: 0
    property real volume: 0
    property int position: 0

    property var results: []
    property string searchedText: ""
    property bool isSearching: false
    property string errorText: ""

    property var shelves: []
    property bool isLoadingHome: false
    property var playlists: []
    property var newestPlaylistIds: []
    property bool isLoadingPlaylists: false
    property var openedPlaylist: null // a card
    property var playlistTracks: []
    property bool isLoadingPlaylist: false
    property var openedArtist: null // a card
    property var artist: null // the loaded page, see src/protocol.rs
    property bool isLoadingArtist: false

    // A click on an artist's name, wherever it is: BrowsePane.qml shows them
    signal artistRequested(card: var)

    // Adding a track to a playlist: with PlaylistPicker.qml, or by dragging it
    // into the sidebar. The choices are those for the track with this id.
    property var trackToAdd: null
    property string choicesTrackId: ""
    property var playlistChoices: []
    property bool isLoadingChoices: false
    property string noticeText: ""

    property string lyricsId: ""
    property string lyrics: ""
    property bool isLoadingLyrics: false

    function send(command: string, details: var): void {
        if (!socket.connected) {
            return;
        }
        const request = Object.assign({
            command: command
        }, details ?? {});
        socket.write(JSON.stringify(request) + "\n");
        socket.flush();
    }

    function search(query: string, kind: string): void {
        const text = query.trim();
        if (text === "" || !socket.connected) {
            return;
        }
        isSearching = true;
        errorText = "";
        searchedText = text;
        send("search", {
            query: text,
            kind: kind
        });
    }

    function loadLyrics(): void {
        const id = currentTrack?.id ?? "";
        if (id === lyricsId || !socket.connected) {
            return;
        }
        lyricsId = id;
        lyrics = "";
        isLoadingLyrics = id !== "";
        if (id !== "") {
            send("lyrics", {
                id: id
            });
        }
    }

    function openTrack(track: var, playlistId: var): void {
        send("open", {
            id: track.id,
            playlist_id: playlistId
        });
    }

    function playPlaylist(id: string): void {
        send("open_playlist", {
            id: id
        });
    }

    function loadHome(): void {
        isLoadingHome = true;
        send("load_home");
    }

    function loadPlaylists(): void {
        isLoadingPlaylists = true;
        send("load_playlists");
    }

    function loadPlaylist(card: var): void {
        openedPlaylist = card;
        playlistTracks = [];
        isLoadingPlaylist = true;
        send("load_playlist", {
            id: card.id
        });
    }

    function showArtist(id: string, name: string): void {
        artistRequested({
            kind: "artist",
            id: id,
            title: name,
            subtitle: "",
            thumbnail: null,
            can_browse: true
        });
    }

    function loadArtist(card: var): void {
        openedArtist = card;
        artist = null;
        isLoadingArtist = true;
        send("load_artist", {
            id: card.id
        });
    }

    function choosePlaylistFor(track: var): void {
        trackToAdd = track;
        loadChoices(track);
    }

    function loadChoices(track: var): void {
        choicesTrackId = track.id;
        playlistChoices = [];
        isLoadingChoices = true;
        send("load_playlist_choices", {
            id: track.id
        });
    }

    function addToPlaylist(track: var, playlistId: string): void {
        send("add_to_playlist", {
            id: track.id,
            playlist_id: playlistId
        });
    }

    // For what this interface can't do, e.g. signing in. On Hyprland, the
    // window may be on a hidden workspace, which the focus brings up.
    function showPear(): void {
        send("show_window");
        focusPear.restart();
    }

    function stopLoading(): void {
        isSearching = false;
        isLoadingHome = false;
        isLoadingPlaylists = false;
        isLoadingPlaylist = false;
        isLoadingArtist = false;
        isLoadingChoices = false;
    }

    function toggleLike(): void {
        send("set_like", {
            status: isLiked ? "INDIFFERENT" : "LIKE"
        });
    }

    function handleMessage(message: var): void {
        switch (message.type) {
        case "state":
            applyState(message);
            break;
        case "position":
            position = message.seconds;
            break;
        case "results":
            applyResults(message);
            break;
        case "lyrics":
            applyLyrics(message);
            break;
        case "home":
            shelves = message.shelves;
            isLoadingHome = false;
            break;
        case "playlists":
            playlists = message.playlists;
            newestPlaylistIds = message.newest ?? [];
            isLoadingPlaylists = false;
            break;
        case "playlist":
            applyPlaylist(message);
            break;
        case "artist":
            applyArtist(message);
            break;
        case "playlist_choices":
            applyChoices(message);
            break;
        case "added_to_playlist":
            applyAdded(message);
            break;
        case "error":
            errorText = message.message;
            stopLoading();
            break;
        }
    }

    function applyState(state: var): void {
        // Setting the same queue again would rebuild the list and lose the
        // scroll position
        if (JSON.stringify(state.queue) !== JSON.stringify(queue)) {
            queue = state.queue;
        }
        isPearConnected = state.is_connected;
        currentIndex = state.current ?? -1;
        isPaused = state.is_paused;
        isLoading = state.is_loading;
        isLiked = state.like_status === "LIKE";
        repeatMode = state.repeat_mode;
        duration = state.duration;
        volume = state.volume;
    }

    // An earlier search may answer later
    function applyResults(message: var): void {
        if (message.query !== searchedText) {
            return;
        }
        results = message.tracks;
        isSearching = false;
    }

    function applyPlaylist(message: var): void {
        if (message.id !== openedPlaylist?.id) {
            return;
        }
        playlistTracks = message.tracks;
        isLoadingPlaylist = false;
    }

    function applyArtist(message: var): void {
        if (message.id !== openedArtist?.id) {
            return;
        }
        artist = message;
        isLoadingArtist = false;
    }

    function applyChoices(message: var): void {
        if (message.id !== choicesTrackId) {
            return;
        }
        playlistChoices = message.choices;
        isLoadingChoices = false;
    }

    function applyAdded(message: var): void {
        const playlist = playlists.find(entry => entry.id === message.playlist_id);
        noticeText = "Added to " + (playlist?.title ?? "the playlist");
        if (message.id === trackToAdd?.id) {
            trackToAdd = null;
        }
        if (message.playlist_id === openedPlaylist?.id) {
            loadPlaylist(openedPlaylist);
        }
    }

    function applyLyrics(message: var): void {
        if (message.id !== lyricsId) {
            return;
        }
        lyrics = message.text ?? "";
        isLoadingLyrics = false;
    }

    onIsPearConnectedChanged: {
        if (!isPearConnected) {
            stopLoading();
            return;
        }
        loadHome();
        loadPlaylists();
    }

    Socket {
        id: socket

        path: Quickshell.env("XDG_RUNTIME_DIR") + "/music-player/control.sock"
        connected: true
        onConnectedChanged: {
            if (!connected) {
                root.isPearConnected = false;
                root.stopLoading();
                root.isLoadingLyrics = false;
                root.lyricsId = "";
            }
        }
        parser: SplitParser {
            onRead: line => root.handleMessage(JSON.parse(line))
        }
    }

    // Until the window is there
    Timer {
        id: focusPear

        interval: 300
        onTriggered: Hyprland.dispatch(`hl.dsp.focus({ window = "class:${root.pearClass}" })`)
    }

    // The daemon may start after the window, or be restarted
    Timer {
        running: !socket.connected
        interval: 1000
        repeat: true
        onTriggered: socket.connected = true
    }

    Timer {
        running: root.noticeText !== ""
        interval: 4000
        onTriggered: root.noticeText = ""
    }

    Timer {
        running: root.errorText !== ""
        interval: 8000
        onTriggered: root.errorText = ""
    }
}
