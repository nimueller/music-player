//! The connection to the script in Pear (`pear/main.js`).

use std::path::PathBuf;
use std::time::Duration;

use anyhow::{Context, Result};
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tokio::net::UnixStream;
use tokio::sync::mpsc;
use tokio::time::sleep;

use crate::player::Input;
use crate::protocol::{PearCommand, PearMessage};

const RETRY_DELAY: Duration = Duration::from_secs(1);

/// Connects again whenever Pear is restarted. Ends with the player.
pub async fn run(
    socket: PathBuf,
    mut commands: mpsc::Receiver<PearCommand>,
    inputs: mpsc::Sender<Input>,
) -> Result<()> {
    loop {
        // Fails while Pear isn't running.
        if let Ok(stream) = UnixStream::connect(&socket).await {
            if let Err(reason) = exchange(stream, &mut commands, &inputs).await {
                eprintln!("lost the connection to Pear: {reason:#}");
            }
            inputs.send(Input::PearDisconnected).await?;
        }
        sleep(RETRY_DELAY).await;
        // Commands that came too late must not run once Pear is back.
        while commands.try_recv().is_ok() {}
    }
}

async fn exchange(
    stream: UnixStream,
    commands: &mut mpsc::Receiver<PearCommand>,
    inputs: &mpsc::Sender<Input>,
) -> Result<()> {
    let (reader, mut writer) = stream.into_split();
    let mut lines = BufReader::new(reader).lines();
    loop {
        tokio::select! {
            line = lines.next_line() => {
                let line = line?.context("Pear was closed")?;
                match serde_json::from_str::<PearMessage>(&line) {
                    Ok(message) => inputs.send(Input::Pear(message)).await?,
                    Err(reason) => eprintln!("unexpected message from Pear: {reason}"),
                }
            }
            command = commands.recv() => {
                let command = command.context("the player has stopped")?;
                let mut line = serde_json::to_string(&command)?;
                line.push('\n');
                writer.write_all(line.as_bytes()).await?;
            }
        }
    }
}
