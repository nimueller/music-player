//! What clients and the daemon send each other: one JSON object per line.

use serde::{Deserialize, Serialize};

use crate::track::Track;

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SearchKind {
    Songs,
    Videos,
}

#[derive(Debug, PartialEq, Deserialize)]
#[serde(tag = "command", rename_all = "snake_case")]
pub enum Request {
    Search {
        query: String,
        kind: SearchKind,
    },
    /// Replaces the queue with the track, followed by its radio.
    Play {
        track: Track,
    },
    Enqueue {
        track: Track,
    },
    Jump {
        index: usize,
    },
    TogglePause,
    Next,
    Previous,
    Seek {
        seconds: f64,
    },
    SetVolume {
        percent: f64,
    },
    ShowVideo {
        visible: bool,
    },
    Lyrics {
        id: String,
    },
    /// The track may be played soon: look up its streams now.
    Prepare {
        id: String,
    },
}

#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum Message {
    /// Sent on connecting and whenever something but the position changes.
    State(PlayerState),
    /// At most once per second of playback, without the whole queue.
    Position {
        seconds: u64,
    },
    Results {
        query: String,
        kind: SearchKind,
        tracks: Vec<Track>,
    },
    Lyrics {
        id: String,
        text: String,
    },
    Error {
        message: String,
    },
}

#[derive(Clone, Debug, Default, PartialEq, Serialize)]
pub struct PlayerState {
    pub queue: Vec<Track>,
    pub current: Option<usize>,
    pub is_paused: bool,
    /// From choosing a track until it can be heard.
    pub is_loading: bool,
    pub is_video_visible: bool,
    pub duration: f64,
    pub volume: f64,
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_a_search() {
        let line = r#"{"command":"search","query":"a song","kind":"videos"}"#;
        let request: Request = serde_json::from_str(line).unwrap();
        let expected = Request::Search {
            query: "a song".to_owned(),
            kind: SearchKind::Videos,
        };
        assert_eq!(request, expected);
    }

    #[test]
    fn reads_a_command_without_arguments() {
        let request: Request = serde_json::from_str(r#"{"command":"toggle_pause"}"#).unwrap();
        assert_eq!(request, Request::TogglePause);
    }

    #[test]
    fn puts_the_state_next_to_its_type() {
        let json = serde_json::to_value(Message::State(PlayerState::default())).unwrap();
        assert_eq!(json["type"], "state");
        assert_eq!(json["current"], serde_json::Value::Null);
    }
}
