#!/usr/bin/env bash
# Builds the player, starts Pear with the script and the daemon, and opens the
# window. If it is open already, it only gets the focus (on Hyprland). If Pear runs without the script or with an older one, it is
# restarted, which interrupts the music. The music goes on when the window is
# closed:
#   systemctl --user stop music-player      stops the daemon
#   journalctl --user -u music-player       shows its messages
# Starting Pear as usual, after quitting it, leaves the script out again.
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

runs_with_script() {
    tr '\0' '\n' <"/proc/$1/cmdline" | grep --quiet --fixed-strings --line-regexp "$project/pear/main.js"
}

# Pear reads the script only when it starts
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

# The wrapper of the Nix package can't pass on Electron's own options, so
# Electron and the app are taken from it.
start_pear() {
    local wrapper
    local electron
    local application
    wrapper="$(realpath "$(command -v pear-desktop)")"
    electron="$(grep --only-matching --max-count=1 '/nix/store/[^" ]*/bin/electron' "$wrapper")" ||
        fail "can't find Electron in $wrapper"
    application="$(grep --only-matching --max-count=1 '/nix/store/[^" ]*/app\.asar' "$wrapper")" ||
        fail "can't find the app in $wrapper"
    rm -f "$pear_socket"
    ELECTRON_FORCE_IS_PACKAGED=1 ELECTRON_IS_DEV=0 \
        setsid --fork "$electron" -r "$project/pear/main.js" "$application" \
        >/dev/null 2>&1 </dev/null
}

if window_is_open; then
    hyprctl dispatch "hl.dsp.focus({ window = \"class:^$app_id\$\" })"
    exit
fi

for program in cargo pear-desktop qs; do
    if ! command -v "$program" >/dev/null; then
        fail "$program isn't installed"
    fi
done

cargo build --release --manifest-path "$project/Cargo.toml" ||
    fail "The build failed. Run $project/run.sh in a terminal to see why."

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
    "$project/target/release/music-player"
# Without Hyprland, at least no second window
exec env MALLOC_CONF="$allocator_options" qs --no-duplicate -p "$project/ui"
