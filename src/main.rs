//! The music player's daemon: searches YouTube Music, keeps the queue and
//! plays it with mpv. User interfaces connect to
//! `$XDG_RUNTIME_DIR/music-player/control.sock` (see `protocol.rs`).
//!
//! With arguments, it stands in for yt-dlp instead (see `resolver.rs`).

mod catalog;
mod mpv;
mod player;
mod protocol;
mod resolver;
mod server;
mod state;
mod track;

use std::fs::DirBuilder;
use std::os::unix::fs::DirBuilderExt;
use std::path::{Path, PathBuf};
use std::process::ExitCode;

use anyhow::{Context, Result};
use tokio::signal::unix::{SignalKind, signal};
use tokio::sync::{broadcast, mpsc};

use crate::player::Player;
use crate::resolver::Preparer;

const INPUT_CAPACITY: usize = 64;
const UPDATE_CAPACITY: usize = 256;
const ONLY_OWNER: u32 = 0o700;

fn main() -> Result<ExitCode> {
    let directory = create_runtime_directory()?;
    let streams = directory.join("streams");
    let arguments: Vec<String> = std::env::args().skip(1).collect();
    if arguments.is_empty() {
        run_daemon(&directory, streams)?;
        return Ok(ExitCode::SUCCESS);
    }
    resolver::run(&arguments, &streams)
}

#[tokio::main(flavor = "current_thread")]
async fn run_daemon(directory: &Path, streams: PathBuf) -> Result<()> {
    let listener = server::bind(&directory.join("control.sock")).await?;
    let program = std::env::current_exe()?;
    let preparer = Preparer::new(program.clone(), streams);
    preparer.clear()?;
    let (_mpv_process, commands, events) =
        mpv::start(&directory.join("mpv.sock"), &program).await?;
    let (input_sender, input_receiver) = mpsc::channel(INPUT_CAPACITY);
    let (updates, _) = broadcast::channel(UPDATE_CAPACITY);
    let player = Player::new(commands, preparer, input_sender.clone(), updates.clone());
    let mut terminate = signal(SignalKind::terminate())?;

    tokio::select! {
        result = player.run(events, input_receiver) => result,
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
