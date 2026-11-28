//! The socket that clients connect to.

use std::io::ErrorKind;
use std::path::Path;

use anyhow::{Context, Result, bail};
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader};
use tokio::net::unix::{OwnedReadHalf, OwnedWriteHalf};
use tokio::net::{UnixListener, UnixStream};
use tokio::sync::broadcast::error::RecvError;
use tokio::sync::{broadcast, mpsc};

use crate::player::Input;
use crate::protocol::{Message, Request};

const REPLY_CAPACITY: usize = 16;

/// Fails if another daemon already answers on the socket.
pub async fn bind(socket: &Path) -> Result<UnixListener> {
    if UnixStream::connect(socket).await.is_ok() {
        bail!("the daemon is already running");
    }
    match std::fs::remove_file(socket) {
        Ok(()) => {}
        Err(reason) if reason.kind() == ErrorKind::NotFound => {}
        Err(reason) => return Err(reason).context("can't remove the old socket"),
    }
    UnixListener::bind(socket).context("can't open the socket")
}

pub async fn serve(
    listener: UnixListener,
    inputs: mpsc::Sender<Input>,
    updates: broadcast::Sender<Message>,
) -> Result<()> {
    loop {
        let (stream, _) = listener.accept().await?;
        let (reader, writer) = stream.into_split();
        let (reply, replies) = mpsc::channel(REPLY_CAPACITY);
        tokio::spawn(write_messages(writer, replies, updates.subscribe()));
        tokio::spawn(read_requests(reader, inputs.clone(), reply));
    }
}

async fn read_requests(
    reader: OwnedReadHalf,
    inputs: mpsc::Sender<Input>,
    reply: mpsc::Sender<Message>,
) {
    let connected = Input::Connected {
        reply: reply.clone(),
    };
    if inputs.send(connected).await.is_err() {
        return;
    }
    let mut lines = BufReader::new(reader).lines();
    // A read error means the same as the end: the client is gone.
    while let Ok(Some(line)) = lines.next_line().await {
        let is_delivered = match serde_json::from_str::<Request>(&line) {
            Ok(request) => {
                let reply = reply.clone();
                inputs.send(Input::Request { request, reply }).await.is_ok()
            }
            Err(reason) => {
                let message = format!("invalid request: {reason}");
                reply.send(Message::Error { message }).await.is_ok()
            }
        };
        if !is_delivered {
            return;
        }
    }
}

/// Ends when the client has disconnected.
async fn write_messages(
    mut writer: OwnedWriteHalf,
    mut replies: mpsc::Receiver<Message>,
    mut updates: broadcast::Receiver<Message>,
) {
    loop {
        let message = tokio::select! {
            reply = replies.recv() => match reply {
                Some(message) => message,
                None => return,
            },
            update = updates.recv() => match update {
                Ok(message) => message,
                // A slow client goes on with the newer messages.
                Err(RecvError::Lagged(_)) => continue,
                Err(RecvError::Closed) => return,
            },
        };
        if write_message(&mut writer, &message).await.is_err() {
            return;
        }
    }
}

async fn write_message(writer: &mut OwnedWriteHalf, message: &Message) -> Result<()> {
    let mut line = serde_json::to_string(message)?;
    line.push('\n');
    writer.write_all(line.as_bytes()).await?;
    Ok(())
}
