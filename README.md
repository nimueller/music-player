# Music Player

> [!WARNING]  
> *Heavily vibecoded with Claude Code Opus 5.5*
>
> Why vibecoding? Because I am lazy and it is way more effective: I can just tell Claude what I want from my music
> player. Every change is still reviewed by hand before it lands.

Another interface for YouTube Music. Pear Desktop plays the music with its
own sign-in; no cookies are exported.

![The home page with quick picks and mixes, the playlists in the sidebar and the queue of the current title](resources/screenshots/home.webp)

<table>
  <tr>
    <td><img src="resources/screenshots/playlist.webp" alt="A playlist, with the lyrics of the current title"></td>
    <td><img src="resources/screenshots/search.webp" alt="Search results"></td>
    <td><img src="resources/screenshots/picker.webp" alt="Adding the current title to a playlist"></td>
  </tr>
  <tr>
    <td>A playlist and the lyrics</td>
    <td>Search</td>
    <td>Adding to a playlist</td>
  </tr>
</table>

The screenshots show invented titles, artists, playlists and covers.

- **Interface** (`ui/`, Quickshell): the home page with its quick picks and
  mixes, search, queue, lyrics, likes and the playback. The playlists stay
  visible in a sidebar: tracks can be dragged to them, and they can be
  sorted, pinned and dragged into an order of their own.
- **Daemon** (`src/`, Rust): searches and fetches lyrics without an account,
  and connects interfaces with Pear. `src/protocol.rs` describes the messages.
- **Script in Pear** (`pear/`): loaded with Electron's `-r`. It opens titles
  like a click in the page does, reports what is playing, loads the home
  page and the playlists and adds titles to them, over a Unix socket that only the user can access. Pear's API server stays off.

The script uses internals of YouTube Music, so an update of it or of Pear can
break it. The rest of the library and the video are only in Pear's window.

The order of the playlists and the pinned ones are only known to this player:
they are in `~/.local/state/music-player/playlists.json`. YouTube Music doesn't
tell when a playlist was created, only (if at all) the order in which they
were added to the library.

Pear is only the backend. Its window has to stay open, as YouTube Music
sometimes stopped playing in a hidden one; closing it opens it again without
the focus. A window rule can keep it out of sight, e.g. on a special workspace
of Hyprland. "Open Pear" below the
playlists brings it up, e.g. to sign in.

## Running it

Needs Quickshell (`qs`) and systemd from the system. Quickshell from Nix
wouldn't have the system's graphics driver.

With Nix, the package brings the daemon, Pear Desktop and a desktop entry:

    nix run github:nimueller/music-player

or, in a flake, `inputs.music-player.packages.${system}.default` in
`home.packages`. Its command is `music-player`.

From a checkout, with Rust and Pear Desktop from Nix:

    ./run.sh

To start the checkout from the app launcher instead, add its entry once, and
again after moving the project. It takes the place of the package's entry
while it exists (in `~/.local/share/applications`).

    ./install-desktop-entry.sh

Starting the player restarts Pear if it runs without the script or with an older one. The music goes on when the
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
| Ctrl+P | Add the current title to a playlist |

## Checks

    ./check.sh

runs what CI runs (`.github/workflows/check.yml`): rustfmt, clippy and the
tests of the daemon, the syntax and tests of the scripts, shellcheck, shfmt,
nixfmt and qmlformat. The tools come from the flake's devShell
(`nix develop`). CI also builds the package.

## TODO

- **Load the page again when it hangs while loading.** Seen once, with Pear
  started at login, a few seconds after the internet connection was up: Pear
  ran and the daemon was connected to `pear.sock`, but YouTube Music never
  answered for minutes, and the window's title was still the bare address. The
  player shows nothing then. `reloadLater` in `pear/main.js` doesn't help, as
  it only acts on Pear's error page, and a load that hangs doesn't fail. Idea:
  a time limit (about 30 seconds) for the page's `dom-ready`, then load it
  again. Why it hung is unknown. Until then: quit Pear, close the player's
  window and open it again. Opening only the window again keeps the hanging
  Pear.
