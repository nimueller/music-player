# Music Player

Another interface for YouTube Music. Pear Desktop plays the music with its
own sign-in; no cookies are exported.

- **Interface** (`ui/`, Quickshell): search, queue, lyrics, likes and the
  playback.
- **Daemon** (`src/`, Rust): searches and fetches lyrics without an account,
  and connects interfaces with Pear. `src/protocol.rs` describes the messages.
- **Script in Pear** (`pear/`): loaded with Electron's `-r`. It opens titles
  like a click in the page does and reports what is playing, over a Unix
  socket that only the user can access. Pear's API server stays off.

The script uses internals of YouTube Music, so an update of it or of Pear can
break it. The library, playlists and the home page are only in Pear's window.

## Running it

Needs Rust, Quickshell and Pear Desktop from Nix.

    ./run.sh

This restarts Pear if it runs without the script. The music goes on when the
window is closed. To stop the daemon:

    systemctl --user stop music-player

To leave the script out again, quit Pear and start it as usual.

| Key | |
|---|---|
| Ctrl+F or / | Search |
| Up, Down, Enter | Choose and play a result |
| Escape | Leave the search field |
| Space | Play or pause (outside the search field) |
| Ctrl+Left, Ctrl+Right | Previous or next title |
| Ctrl+L | Like, or take it back |

## Checks

    cargo fmt --check
    cargo clippy --all-targets -- -D warnings
    cargo test
    node --check pear/main.js && node --check pear/page.js
