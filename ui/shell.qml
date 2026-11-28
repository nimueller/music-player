//@ pragma AppId music-player
import QtQuick
import QtQuick.Layouts
import Quickshell

ShellRoot {
    FloatingWindow {
        id: window

        title: "Music Player"
        implicitWidth: 1440
        implicitHeight: 820
        minimumSize: Qt.size(1100, 560)
        color: Theme.base
        // Closing the window only ends the interface, the music goes on
        onVisibleChanged: {
            if (!visible) {
                Qt.quit();
            }
        }

        // A text field with the keyboard gets the space bar first
        Shortcut {
            sequence: "Space"
            onActivated: Player.send("toggle_pause")
        }
        Shortcut {
            sequences: ["Ctrl+F", "/"]
            onActivated: browsePane.focusSearch()
        }
        Shortcut {
            sequence: "Ctrl+Right"
            onActivated: Player.send("next")
        }
        Shortcut {
            sequence: "Ctrl+Left"
            onActivated: Player.send("previous")
        }
        Shortcut {
            sequence: "Ctrl+L"
            onActivated: Player.toggleLike()
        }
        Shortcut {
            sequence: "Ctrl+P"
            enabled: Player.currentTrack !== null
            onActivated: Player.choosePlaylistFor(Player.currentTrack)
        }
        Shortcut {
            sequence: "Escape"
            enabled: Player.trackToAdd !== null
            onActivated: Player.trackToAdd = null
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.spacing
            spacing: Theme.spacing

            Label {
                Layout.fillWidth: true
                visible: text !== ""
                color: Theme.error
                text: {
                    if (!Player.isDaemonConnected) {
                        return "Waiting for the daemon…";
                    }
                    if (!Player.isPearConnected) {
                        return "Waiting for Pear: start it with run.sh";
                    }
                    return Player.errorText;
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.spacing

                Sidebar {
                    Layout.fillHeight: true
                    Layout.preferredWidth: 260
                    onOpened: card => browsePane.showPlaylist(card)
                }
                BrowsePane {
                    id: browsePane

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 3
                }
                NowPlaying {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 2
                }
            }

            Controls {
                Layout.fillWidth: true
            }
        }

        PlaylistPicker {
            anchors.fill: parent
            visible: Player.trackToAdd !== null
        }

        DragLabel {}

        Notice {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 100
        }
    }
}
