pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// The connection to the daemon (src/protocol.rs describes the messages).
Singleton {
    id: root

    readonly property bool isConnected: socket.connected
    property var queue: []
    property int currentIndex: -1
    readonly property var currentTrack: queue[currentIndex] ?? null
    property bool isPaused: false
    property bool isLoading: false
    property bool isVideoVisible: false
    property real duration: 0
    property real volume: 100
    property int position: 0

    property var results: []
    property bool isSearching: false
    property string errorText: ""

    function send(request: var): void {
        if (!socket.connected) {
            return;
        }
        socket.write(JSON.stringify(request) + "\n");
        socket.flush();
    }

    function search(query: string, kind: string): void {
        if (query.trim() === "" || !socket.connected) {
            return;
        }
        isSearching = true;
        errorText = "";
        send({
            command: "search",
            query: query.trim(),
            kind: kind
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
            results = message.tracks;
            isSearching = false;
            break;
        case "error":
            errorText = message.message;
            isSearching = false;
            break;
        }
    }

    function applyState(state: var): void {
        const previousId = currentTrack?.id;
        queue = state.queue;
        currentIndex = state.current ?? -1;
        isPaused = state.is_paused;
        isLoading = state.is_loading;
        isVideoVisible = state.is_video_visible;
        duration = state.duration;
        volume = state.volume;
        if (currentTrack?.id !== previousId) {
            position = 0;
        }
    }

    Socket {
        id: socket

        path: Quickshell.env("XDG_RUNTIME_DIR") + "/music-player/control.sock"
        connected: true
        onConnectedChanged: {
            if (!connected) {
                root.isSearching = false;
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
