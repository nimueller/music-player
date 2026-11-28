//! Connects the interfaces with Pear and the catalog. One task owns the
//! state, so nothing needs a lock; network calls run in tasks of their own.

use std::sync::Arc;

use anyhow::Result;
use tokio::sync::{broadcast, mpsc};

use crate::catalog::Catalog;
use crate::protocol::{Message, PearCommand, PearMessage, PlayerState, Request, SearchKind};

pub enum Input {
    Connected {
        reply: mpsc::Sender<Message>,
    },
    Request {
        request: Request,
        reply: mpsc::Sender<Message>,
    },
    Pear(PearMessage),
    PearDisconnected,
}

pub struct Player {
    catalog: Arc<Catalog>,
    state: PlayerState,
    position: u64,
    commands: mpsc::Sender<PearCommand>,
    updates: broadcast::Sender<Message>,
}

impl Player {
    pub fn new(commands: mpsc::Sender<PearCommand>, updates: broadcast::Sender<Message>) -> Self {
        Self {
            catalog: Arc::default(),
            state: PlayerState::default(),
            position: 0,
            commands,
            updates,
        }
    }

    pub async fn run(mut self, mut inputs: mpsc::Receiver<Input>) -> Result<()> {
        while let Some(input) = inputs.recv().await {
            self.handle_input(input).await?;
        }
        Ok(())
    }

    async fn handle_input(&mut self, input: Input) -> Result<()> {
        match input {
            Input::Connected { reply } => self.greet(&reply).await,
            Input::Request { request, reply } => self.handle_request(request, reply).await?,
            Input::Pear(message) => self.handle_pear(message),
            Input::PearDisconnected => self.set_state(PlayerState::default()),
        }
        Ok(())
    }

    async fn greet(&self, reply: &mpsc::Sender<Message>) {
        let seconds = self.position;
        send_reply(reply, Message::State(self.state.clone())).await;
        send_reply(reply, Message::Position { seconds }).await;
    }

    async fn handle_request(&self, request: Request, reply: mpsc::Sender<Message>) -> Result<()> {
        match request {
            Request::Search { query, kind } => self.search(query, kind, reply),
            Request::Lyrics { id } => self.fetch_lyrics(id, reply),
            Request::Pear(command) if self.state.is_connected => {
                self.commands.send(command).await?;
            }
            Request::Pear(_) => {
                send_reply(&reply, error("Pear isn't connected".to_owned())).await;
            }
        }
        Ok(())
    }

    fn handle_pear(&mut self, message: PearMessage) {
        match message {
            PearMessage::State(state) => self.set_state(PlayerState {
                is_connected: true,
                ..state
            }),
            PearMessage::Position { seconds } => {
                self.position = seconds;
                self.broadcast(Message::Position { seconds });
            }
            PearMessage::Error { message } => self.broadcast(error(message)),
            PearMessage::Content(content) => self.broadcast(Message::Content(content)),
        }
    }

    fn set_state(&mut self, state: PlayerState) {
        self.state = state;
        self.broadcast(Message::State(self.state.clone()));
    }

    fn search(&self, query: String, kind: SearchKind, reply: mpsc::Sender<Message>) {
        let catalog = Arc::clone(&self.catalog);
        tokio::spawn(async move {
            let message = match catalog.search(&query, kind).await {
                Ok(tracks) => Message::Results {
                    query,
                    kind,
                    tracks,
                },
                Err(reason) => error(format!("search failed: {reason:#}")),
            };
            send_reply(&reply, message).await;
        });
    }

    /// Many titles have no lyrics, which the library reports as an error.
    fn fetch_lyrics(&self, id: String, reply: mpsc::Sender<Message>) {
        let catalog = Arc::clone(&self.catalog);
        tokio::spawn(async move {
            let text = catalog
                .lyrics(&id)
                .await
                .inspect_err(|reason| eprintln!("no lyrics for {id}: {reason:#}"))
                .ok();
            send_reply(&reply, Message::Lyrics { id, text }).await;
        });
    }

    fn broadcast(&self, message: Message) {
        // Only fails without clients. They get the state when they connect.
        let _ = self.updates.send(message);
    }
}

/// A client that has disconnected no longer needs its answer.
async fn send_reply(reply: &mpsc::Sender<Message>, message: Message) {
    let _ = reply.send(message).await;
}

fn error(message: String) -> Message {
    Message::Error { message }
}
