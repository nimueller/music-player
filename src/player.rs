//! Carries out the clients' requests. One task owns the queue and mpv, so
//! nothing needs a lock; slow network calls run in tasks of their own.

use std::sync::Arc;

use anyhow::Result;
use serde_json::{Value, json};
use tokio::sync::{broadcast, mpsc};

use crate::catalog::Catalog;
use crate::mpv::{MpvCommands, MpvEvent, MpvEvents};
use crate::protocol::{Message, Request, SearchKind};
use crate::resolver::Preparer;
use crate::state::Playback;
use crate::track::Track;

const MAX_VOLUME: f64 = 100.0;
// The first results are the likeliest to be played.
const PREPARED_RESULTS: usize = 3;

/// What reaches the player from outside of mpv.
pub enum Input {
    Connected {
        reply: mpsc::Sender<Message>,
    },
    Request {
        request: Request,
        reply: mpsc::Sender<Message>,
    },
    Radio {
        generation: u64,
        tracks: Vec<Track>,
    },
}

pub struct Player {
    mpv: MpvCommands,
    catalog: Arc<Catalog>,
    preparer: Preparer,
    playback: Playback,
    // Counts the replaced queues: a radio that arrives late for an earlier
    // queue is dropped.
    generation: u64,
    inputs: mpsc::Sender<Input>,
    updates: broadcast::Sender<Message>,
}

impl Player {
    pub fn new(
        mpv: MpvCommands,
        preparer: Preparer,
        inputs: mpsc::Sender<Input>,
        updates: broadcast::Sender<Message>,
    ) -> Self {
        Self {
            mpv,
            catalog: Arc::default(),
            preparer,
            playback: Playback::default(),
            generation: 0,
            inputs,
            updates,
        }
    }

    /// Runs until mpv is closed.
    pub async fn run(
        mut self,
        mut events: MpvEvents,
        mut inputs: mpsc::Receiver<Input>,
    ) -> Result<()> {
        // Reading a line isn't cancel safe in general, but Lines::next_line
        // keeps what it has read, so select! can drop the future.
        loop {
            tokio::select! {
                event = events.next() => self.handle_event(event?),
                Some(input) = inputs.recv() => self.handle_input(input).await?,
            }
        }
    }

    fn handle_event(&mut self, event: MpvEvent) {
        let message = match event {
            MpvEvent::Property { name, value } => self.playback.apply(&name, &value),
            MpvEvent::Loading => self.playback.set_loading(true),
            MpvEvent::Loaded => self.playback.set_loading(false),
            MpvEvent::PlaybackFailed { reason } => Some(self.handle_failure(&reason)),
            MpvEvent::CommandFailed { reason } => Some(error(format!("mpv: {reason}"))),
        };
        if let Some(message) = message {
            self.broadcast(message);
        }
        self.prepare_next();
    }

    /// A prepared stream may have stopped working: the next try looks it up
    /// again.
    fn handle_failure(&mut self, reason: &str) -> Message {
        if let Some(state) = self.playback.set_loading(false) {
            self.broadcast(state);
        }
        if let Err(problem) = self.preparer.clear() {
            eprintln!("can't clear the prepared streams: {problem:#}");
        }
        error(format!("can't play: {reason}"))
    }

    /// Does nothing if the track was already prepared.
    fn prepare_next(&self) {
        if let Some(track) = self.playback.next_track() {
            self.preparer.prepare(&track.id);
        }
    }

    async fn handle_input(&mut self, input: Input) -> Result<()> {
        match input {
            Input::Connected { reply } => {
                let state = Message::State(self.playback.state.clone());
                send_reply(&reply, state).await;
                Ok(())
            }
            Input::Request { request, reply } => self.handle_request(request, reply).await,
            Input::Radio { generation, tracks } => self.add_radio(generation, tracks).await,
        }
    }

    async fn handle_request(
        &mut self,
        request: Request,
        reply: mpsc::Sender<Message>,
    ) -> Result<()> {
        match request {
            Request::Search { query, kind } => self.search(query, kind, reply),
            Request::Prepare { id } => self.preparer.prepare(&id),
            Request::Lyrics { id } => self.fetch_lyrics(id, reply),
            Request::Play { track } | Request::Enqueue { track } if !track.has_valid_id() => {
                send_reply(&reply, error("invalid video id".to_owned())).await;
            }
            Request::Play { track } => self.play(track).await?,
            Request::Enqueue { track } => {
                self.append(vec![track]).await?;
            }
            Request::Jump { index } => self.jump(index).await?,
            Request::TogglePause => self.mpv.send(json!(["cycle", "pause"])).await?,
            Request::Next => self.mpv.send(json!(["playlist-next", "weak"])).await?,
            Request::Previous => self.mpv.send(json!(["playlist-prev", "weak"])).await?,
            Request::Seek { seconds } => {
                self.mpv.send(json!(["seek", seconds, "absolute"])).await?;
            }
            Request::SetVolume { percent } => {
                let volume = percent.clamp(0.0, MAX_VOLUME);
                self.mpv.set("volume", json!(volume)).await?;
            }
            Request::ShowVideo { visible } => {
                self.mpv.set("vid", video_track(visible)).await?;
            }
        }
        Ok(())
    }

    async fn play(&mut self, track: Track) -> Result<()> {
        self.generation += 1;
        self.mpv.replace(&track).await?;
        self.fetch_radio(track.id.clone());
        self.playback.state.queue = vec![track];
        // mpv doesn't report the position again if it was 0 before.
        self.playback.state.current = Some(0);
        self.playback.state.is_loading = true;
        self.broadcast_state();
        Ok(())
    }

    async fn append(&mut self, tracks: Vec<Track>) -> Result<()> {
        for track in tracks {
            self.mpv.append(&track).await?;
            self.playback.state.queue.push(track);
        }
        self.prepare_next();
        self.broadcast_state();
        Ok(())
    }

    async fn add_radio(&mut self, generation: u64, tracks: Vec<Track>) -> Result<()> {
        if generation != self.generation {
            return Ok(());
        }
        let queue = &self.playback.state.queue;
        let new_tracks = tracks_to_add(queue, tracks);
        self.append(new_tracks).await
    }

    async fn jump(&mut self, index: usize) -> Result<()> {
        if index >= self.playback.state.queue.len() {
            return Ok(());
        }
        self.mpv.set("playlist-pos", json!(index)).await?;
        self.mpv.set("pause", json!(false)).await
    }

    fn search(&self, query: String, kind: SearchKind, reply: mpsc::Sender<Message>) {
        let catalog = Arc::clone(&self.catalog);
        let preparer = self.preparer.clone();
        tokio::spawn(async move {
            let message = match catalog.search(&query, kind).await {
                Ok(tracks) => {
                    for track in tracks.iter().take(PREPARED_RESULTS) {
                        preparer.prepare(&track.id);
                    }
                    Message::Results {
                        query,
                        kind,
                        tracks,
                    }
                }
                Err(reason) => error(format!("search failed: {reason:#}")),
            };
            send_reply(&reply, message).await;
        });
    }

    fn fetch_lyrics(&self, id: String, reply: mpsc::Sender<Message>) {
        let catalog = Arc::clone(&self.catalog);
        tokio::spawn(async move {
            let message = match catalog.lyrics(&id).await {
                Ok(text) => Message::Lyrics { id, text },
                Err(reason) => error(format!("no lyrics: {reason:#}")),
            };
            send_reply(&reply, message).await;
        });
    }

    fn fetch_radio(&self, id: String) {
        let catalog = Arc::clone(&self.catalog);
        let generation = self.generation;
        let inputs = self.inputs.clone();
        let updates = self.updates.clone();
        tokio::spawn(async move {
            match catalog.radio(&id).await {
                Ok(tracks) => {
                    // Only fails while the daemon is stopping.
                    let _ = inputs.send(Input::Radio { generation, tracks }).await;
                }
                Err(reason) => {
                    // Only fails without clients.
                    let _ = updates.send(error(format!("no radio: {reason:#}")));
                }
            }
        });
    }

    fn broadcast_state(&self) {
        self.broadcast(Message::State(self.playback.state.clone()));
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

fn video_track(visible: bool) -> Value {
    if visible { json!("auto") } else { json!("no") }
}

/// The radio starts with the track it was made from.
fn tracks_to_add(queue: &[Track], tracks: Vec<Track>) -> Vec<Track> {
    tracks
        .into_iter()
        .filter(Track::has_valid_id)
        .filter(|track| queue.iter().all(|queued| queued.id != track.id))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::track::sample;

    #[test]
    fn adds_only_new_playable_tracks() {
        let queue = [sample("dQw4w9WgXcQ")];
        let radio = vec![
            sample("dQw4w9WgXcQ"),
            sample("i_Q88T1HI_w"),
            sample("invalid"),
        ];
        assert_eq!(tracks_to_add(&queue, radio), [sample("i_Q88T1HI_w")]);
    }
}
