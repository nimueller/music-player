import QtQuick
import QtQuick.Layouts
import Quickshell

ShellRoot {
    FloatingWindow {
        id: window

        title: "Music Player"
        implicitWidth: 1100
        implicitHeight: 720
        color: Theme.base
        // Closing the window only ends the interface, the music goes on
        onVisibleChanged: {
            if (!visible) {
                Qt.quit();
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.spacing
            spacing: Theme.spacing

            Label {
                visible: !Player.isConnected || Player.errorText !== ""
                Layout.fillWidth: true
                text: Player.isConnected ? Player.errorText : "Waiting for the daemon…"
                color: Theme.error
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: Theme.spacing * 2

                SearchPane {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 3
                }
                QueuePane {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 2
                }
            }

            Controls {
                Layout.fillWidth: true
            }
        }
    }
}
