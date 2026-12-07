#!/usr/bin/env bash
# Runs the player from this checkout: builds the daemon and starts it with
# Pear Desktop from the PATH (launch.sh describes the rest). Installed with
# Nix, the command `music-player` does the same from the store.
set -euo pipefail

project="$(dirname "$(realpath "$0")")"

# Started from the launcher, nobody would see the message
fail() {
    echo "$1" >&2
    if [[ ! -t 2 ]] && command -v notify-send >/dev/null; then
        notify-send --app-name="Music Player" "Music Player can't start" "$1"
    fi
    exit 1
}

for program in cargo pear-desktop; do
    if ! command -v "$program" >/dev/null; then
        fail "$program isn't installed"
    fi
done

cargo build --release --manifest-path "$project/Cargo.toml" ||
    fail "The build failed. Run $project/run.sh in a terminal to see why."

# The wrapper of the Nix package can't pass on Electron's own options, so
# Electron and the app are taken from it.
wrapper="$(realpath "$(command -v pear-desktop)")"
electron="$(grep --only-matching --max-count=1 '/nix/store/[^" ]*/bin/electron' "$wrapper")" ||
    fail "can't find Electron in $wrapper"
application="$(grep --only-matching --max-count=1 '/nix/store/[^" ]*/app\.asar' "$wrapper")" ||
    fail "can't find the app in $wrapper"

exec "$project/launch.sh" "$project/target/release/music-player" "$electron" "$application"
