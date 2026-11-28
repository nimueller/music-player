pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The connection to the daemon (src/protocol.rs describes the messages).
Singleton {
    id: root

    readonly property bool isDaemonConnected: socket.connected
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
        case "error":
            errorText = message.message;
            isSearching = false;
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

    function applyLyrics(message: var): void {
        if (message.id !== lyricsId) {
            return;
        }
        lyrics = message.text ?? "";
        isLoadingLyrics = false;
    }

    Socket {
        id: socket

        path: Quickshell.env("XDG_RUNTIME_DIR") + "/music-player/control.sock"
        connected: true
        onConnectedChanged: {
            if (!connected) {
                root.isPearConnected = false;
                root.isSearching = false;
                root.isLoadingLyrics = false;
                root.lyricsId = "";
            }
        }
        parser: SplitParser {
            onRead: line => root.handleMessage(JSON.parse(line))
        }
    }

    // The daemon may start after the window, or be restarted
    Timer {
        running: !socket.connected
        interval: 1000
        repeat: true
        onTriggered: socket.connected = true
    }

    Timer {
        running: root.errorText !== ""
        interval: 8000
        onTriggered: root.errorText = ""
    }
}
