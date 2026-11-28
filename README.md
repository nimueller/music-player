# Music Player

A fast player for YouTube Music, as a prototype that needs no account.

- **Daemon** (`src/`, Rust): search, radio, lyrics and the queue. It runs mpv
  and controls it over a socket.
- **Interface** (`ui/`, Quickshell): connects to the daemon's socket. Any other
  interface can do the same; `src/protocol.rs` describes the messages.
- **mpv** plays the sound and shows videos in a window of its own. It opens the
  streams with yt-dlp and decodes on the GPU where it can. It has to come from
  the system, not from Nix, to find the NVIDIA driver.

YouTube makes most streams available only some seconds after they were looked
up, depending on the ads it would show. The player keeps to that time, but
looks up early what is likely to be played: the next track, the first search
results and the track under the mouse (`src/resolver.rs`). Other tracks still
take several seconds to start.

## Running it

Needs Rust, mpv, yt-dlp, Deno and Quickshell; with mpv-mpris, media keys and
media menus work, too.

    ./run.sh

The music goes on when the window is closed. To stop it:

    systemctl --user stop music-player

## Checks

    cargo fmt --check
    cargo clippy --all-targets -- -D warnings
    cargo test

`MUSIC_PLAYER_MPV_OPTIONS="--vo=null --ao=null"` runs the daemon without sound
and video.

The calls to YouTube aren't an official API and can break when it changes.

## Next steps

- [ ] 4K playback and synchronisation in a real mpv window
- [ ] Lyrics in the interface (the daemon already delivers them)
- [ ] Keep the queue across restarts
- [ ] Library, likes and playlists: needs a sign-in, kept in the keyring
- [ ] Video inside the interface
