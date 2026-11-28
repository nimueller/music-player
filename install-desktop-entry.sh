#!/usr/bin/env bash
# Adds the player to the user's app launcher. The entry has the project's path:
# run this again after moving it. Its name is also the window's app id
# (ui/shell.qml), which is how desktops find the window's name and icon.
set -euo pipefail

project="$(dirname "$(realpath "$0")")"
applications="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
entry="$applications/music-player.desktop"

mkdir -p "$applications"
cat >"$entry" <<ENTRY
[Desktop Entry]
Type=Application
Name=Music Player
Comment=Play YouTube Music
Exec="$project/run.sh"
Icon=$project/resources/music-player.svg
Terminal=false
Categories=AudioVideo;Audio;Player;
Keywords=YouTube;Music;
StartupWMClass=music-player
ENTRY
echo "Created $entry"
