pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "playlist-order.mjs" as Order

// How the sidebar sorts the playlists and which are pinned, kept across
// restarts
Singleton {
    id: root

    readonly property string stateHome: Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"
    readonly property string sort: adapter.sort
    readonly property var pinnedIds: adapter.pinned
    readonly property var arranged: Order.arrange(Player.playlists, adapter.sort, adapter.order, Player.newestPlaylistIds, adapter.pinned)

    function chooseSort(newSort: string): void {
        // The custom order starts with what is shown
        if (newSort === Order.CUSTOM && adapter.order.length === 0) {
            adapter.order = arranged.map(playlist => playlist.id);
        }
        adapter.sort = newSort;
        file.writeAdapter();
    }

    function togglePin(id: string): void {
        adapter.pinned = Order.toggle(adapter.pinned, id);
        file.writeAdapter();
    }

    // Moving a playlist always leads to the custom order
    function move(movedId: string, targetId: string, isAfter: bool): void {
        const ids = arranged.map(playlist => playlist.id);
        adapter.order = Order.move(ids, movedId, targetId, isAfter);
        adapter.sort = Order.CUSTOM;
        file.writeAdapter();
    }

    FileView {
        id: file

        path: root.stateHome + "/music-player/playlists.json"
        blockLoading: true
        // It doesn't exist before the first change
        printErrors: false
        onSaveFailed: error => Player.errorText = "Can't save the order of the playlists: " + FileViewError.toString(error)

        JsonAdapter {
            id: adapter

            property string sort: Order.ALPHABETICAL
            property list<string> order: []
            property list<string> pinned: []
        }
    }
}
