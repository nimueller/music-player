pragma Singleton

import QtQuick
import Quickshell

// What the mouse is dragging: a track (to a playlist) or a playlist (to
// another place in the sidebar). Where it is dropped is decided by its
// position when the button is released: unlike DropArea, that stays right
// while the sidebar scrolls under the mouse.
Singleton {
    id: root

    property var track: null
    property var playlist: null
    property point position // in the window
    readonly property bool isActive: track !== null || playlist !== null

    signal dropped

    function startTrack(newTrack: var): void {
        track = newTrack;
        Player.loadChoices(newTrack);
    }

    function startPlaylist(newPlaylist: var): void {
        playlist = newPlaylist;
    }

    function drop(): void {
        dropped();
        cancel();
    }

    function cancel(): void {
        track = null;
        playlist = null;
    }
}
