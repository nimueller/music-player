#!/usr/bin/env bash
# Starts Pear with the script and the daemon, and opens the window. If it is
# open already, it only gets the focus (on Hyprland). If Pear runs without the
# script or with an older one, it is restarted, which interrupts the music.
# The music goes on when the window is closed:
#   systemctl --user stop music-player      stops the daemon
#   journalctl --user -u music-player       shows its messages
# Starting Pear as usual, after quitting it, leaves the script out again.
#
# Usage: launch.sh DAEMON ELECTRON APP_ASAR
#   DAEMON     the built daemon (src/)
#   ELECTRON   Pear's Electron, and APP_ASAR its app: Pear's own command can't
#              pass on Electron's options, so the script is loaded with these
# run.sh passes them from a checkout, the Nix package (package.nix) from the
# store. pear/ and ui/ are taken from next to this script.
set -euo pipefail

project="$(dirname "$(realpath "$0")")"
pear_socket="${XDG_RUNTIME_DIR:?}/music-player/pear.sock"
quit_attempts=60
app_id=music-player # also in ui/shell.qml
# For the window: Quickshell's allocator (jemalloc) otherwise keeps much of the
# memory that loading the covers needed, about 70 MiB.
allocator_options=narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0

# Started from the launcher, nobody would see the message
fail() {
    echo "$1" >&2
    if [[ ! -t 2 ]] && command -v notify-send >/dev/null; then
        notify-send --app-name="Music Player" "Music Player can't start" "$1"
    fi
    exit 1
}

if (($# != 3)); then
    fail "Usage: launch.sh DAEMON ELECTRON APP_ASAR"
fi
daemon="$1"
electron="$2"
application="$3"

window_is_open() {
    command -v hyprctl >/dev/null || return 1
    hyprctl clients -j | grep --quiet "\"class\": \"$app_id\""
}

# Pear's main process: the others have a --type
find_pear() {
    local process
    local command_line
    for process in $(pgrep -x electron); do
        # The process may have ended since pgrep
        command_line="$(tr '\0' ' ' 2>/dev/null <"/proc/$process/cmdline")" || continue
        if [[ $command_line == *pear-desktop/resources/app.asar* && $command_line != *--type=* ]]; then
            echo "$process"
        fi
    done
}

# From the Nix store, a changed script has a new path
runs_with_script() {
    tr '\0' '\n' <"/proc/$1/cmdline" | grep --quiet --fixed-strings --line-regexp "$project/pear/main.js"
}

# Pear reads the script only when it starts. In a checkout, the path stays
# the same when the script changes.
started_before_script_changed() {
    local running_seconds
    local changed
    running_seconds="$(ps -o etimes= -p "$1")"
    changed="$(stat --format=%Y "$project"/pear/*.js | sort --numeric-sort | tail -n 1)"
    (($(date +%s) - running_seconds < changed))
}

quit_pear() {
    kill -TERM "$1"
    for ((attempt = 0; attempt < quit_attempts; attempt++)); do
        if [[ -z "$(find_pear)" ]]; then
            return
        fi
        sleep 0.25
    done
    fail "Pear doesn't quit. Close it and try again."
}

start_pear() {
    rm -f "$pear_socket"
    ELECTRON_FORCE_IS_PACKAGED=1 ELECTRON_IS_DEV=0 \
        setsid --fork "$electron" -r "$project/pear/main.js" "$application" \
        >/dev/null 2>&1 </dev/null
}

if window_is_open; then
    hyprctl dispatch "hl.dsp.focus({ window = \"class:^$app_id\$\" })"
    exit
fi

if ! command -v qs >/dev/null; then
    fail "Quickshell (qs) isn't installed"
fi

pear="$(find_pear)"
if [[ -z $pear ]]; then
    start_pear
elif ! runs_with_script "$pear" || started_before_script_changed "$pear"; then
    echo "Restarting Pear with the script"
    quit_pear "$pear"
    start_pear
fi

# Restarting it doesn't interrupt the music and runs the current build
if systemctl --user --quiet is-active music-player; then
    systemctl --user stop music-player
fi
systemd-run --user --collect --unit=music-player \
    --property=Restart=on-failure --property=RestartSec=1 \
    "$daemon"
# Without Hyprland, at least no second window
exec env MALLOC_CONF="$allocator_options" qs --no-duplicate -p "$project/ui"
