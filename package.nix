# The player from the Nix store: `music-player` (launch.sh with the daemon and
# Pear's Electron), its desktop entry and icon. Quickshell, systemd and
# Hyprland come from the system, like the session they run in: Quickshell
# from Nix wouldn't have the system's graphics driver.
{
  lib,
  rustPlatform,
  makeWrapper,
  pkg-config,
  copyDesktopItems,
  makeDesktopItem,
  aws-lc,
  pear-desktop,
}:
rustPlatform.buildRustPackage {
  pname = "music-player";
  version = "0.1.0";

  # Only what the package uses, so that changing the rest doesn't rebuild it
  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./Cargo.toml
      ./Cargo.lock
      ./src
      ./pear
      ./ui
      ./resources
      ./launch.sh
    ];
  };

  cargoLock.lockFile = ./Cargo.lock;

  nativeBuildInputs = [
    pkg-config
    makeWrapper
    copyDesktopItems
  ];
  # For the TLS of reqwest: nixpkgs builds aws-lc-sys against this one, found
  # with pkg-config
  buildInputs = [ aws-lc ];

  # Pear's command runs Electron with its app, but can't pass on Electron's
  # own options. Taken from it here, a change of that command fails the
  # build instead of the start.
  postInstall = ''
    wrapper=${lib.getExe pear-desktop}
    electron="$(grep --only-matching --max-count=1 '/nix/store/[^" ]*/bin/electron' "$wrapper")"
    application="$(grep --only-matching --max-count=1 '/nix/store/[^" ]*/app\.asar' "$wrapper")"

    share=$out/share/music-player
    mkdir -p $share $out/libexec
    cp -r pear ui launch.sh $share/
    mv $out/bin/music-player $out/libexec/music-player-daemon
    makeWrapper $share/launch.sh $out/bin/music-player \
      --add-flags "$out/libexec/music-player-daemon $electron $application"

    install -D --mode=644 resources/music-player.svg \
      $out/share/icons/hicolor/scalable/apps/music-player.svg
  '';

  # The name is also the window's app id (ui/shell.qml), which is how desktops
  # find the window's name and icon
  desktopItems = [
    (makeDesktopItem {
      name = "music-player";
      desktopName = "Music Player";
      comment = "Play YouTube Music";
      exec = "music-player";
      icon = "music-player";
      categories = [
        "AudioVideo"
        "Audio"
        "Player"
      ];
      keywords = [
        "YouTube"
        "Music"
      ];
      startupWMClass = "music-player";
    })
  ];

  meta = {
    description = "Another interface for YouTube Music, with Pear Desktop as its backend";
    homepage = "https://github.com/nimueller/music-player";
    mainProgram = "music-player";
    platforms = lib.platforms.linux;
  };
}
