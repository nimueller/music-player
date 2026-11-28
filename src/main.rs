//! The music player's daemon: searches YouTube Music and connects user
//! interfaces with Pear Desktop, which plays the music. They connect to
//! `$XDG_RUNTIME_DIR/music-player/control.sock` (see `protocol.rs`).

mod catalog;
mod pear;
mod player;
mod protocol;
mod server;
mod track;

use std::fs::DirBuilder;
use std::os::unix::fs::DirBuilderExt;
use std::path::PathBuf;

use anyhow::{Context, Result};
use tokio::signal::unix::{SignalKind, signal};
use tokio::sync::{broadcast, mpsc};

use crate::player::Player;

const CHANNEL_CAPACITY: usize = 64;
const ONLY_OWNER: u32 = 0o700;

#[tokio::main(flavor = "current_thread")]
async fn main() -> Result<()> {
    let directory = create_runtime_directory()?;
    let listener = server::bind(&directory.join("control.sock")).await?;
    let (input_sender, input_receiver) = mpsc::channel(CHANNEL_CAPACITY);
    let (command_sender, command_receiver) = mpsc::channel(CHANNEL_CAPACITY);
    let (updates, _) = broadcast::channel(CHANNEL_CAPACITY);
    let player = Player::new(command_sender, updates.clone());
    let pear_socket = directory.join("pear.sock");
    let mut terminate = signal(SignalKind::terminate())?;

    tokio::select! {
        result = player.run(input_receiver) => result,
        result = pear::run(pear_socket, command_receiver, input_sender.clone()) => result,
        result = server::serve(listener, input_sender, updates) => result,
        _ = terminate.recv() => Ok(()),
        result = tokio::signal::ctrl_c() => result.context("can't wait for Ctrl+C"),
    }
}

fn create_runtime_directory() -> Result<PathBuf> {
    let runtime = std::env::var_os("XDG_RUNTIME_DIR").context("XDG_RUNTIME_DIR isn't set")?;
    let directory = PathBuf::from(runtime).join("music-player");
    DirBuilder::new()
        .recursive(true)
        .mode(ONLY_OWNER)
        .create(&directory)
        .context("can't create the runtime directory")?;
    Ok(directory)
}
