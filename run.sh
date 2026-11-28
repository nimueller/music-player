#!/usr/bin/env bash
# Builds the player, starts the daemon if it isn't running and opens the
# window. The daemon keeps playing when the window is closed:
#   systemctl --user stop music-player      stops it
#   journalctl --user -u music-player       shows its messages
set -euo pipefail

project="$(dirname "$(realpath "$0")")"

for program in mpv yt-dlp deno qs; do
    if ! command -v "$program" >/dev/null; then
        echo "$program isn't installed" >&2
        exit 1
    fi
done

cargo build --release --manifest-path "$project/Cargo.toml"
if ! systemctl --user --quiet is-active music-player; then
    systemd-run --user --collect --unit=music-player \
        --property=Restart=on-failure --property=RestartSec=1 \
        "$project/target/release/music-player"
fi
exec qs -p "$project/ui"
