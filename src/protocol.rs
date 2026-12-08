//! What the interfaces, the daemon and Pear (`pear/main.js`) send each other:
//! one JSON object per line.

use serde::{Deserialize, Serialize};

use crate::track::{Card, PlaylistChoice, Shelf, Track};

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SearchKind {
    Songs,
    Videos,
}

/// From an interface to the daemon.
#[derive(Debug, PartialEq, Deserialize)]
#[serde(tag = "command", rename_all = "snake_case")]
pub enum Request {
    Search {
        query: String,
        kind: SearchKind,
    },
    Lyrics {
        id: String,
    },
    #[serde(untagged)]
    Pear(PearCommand),
}

/// Passed on to Pear, which checks the arguments.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "command", rename_all = "snake_case")]
pub enum PearCommand {
    /// Plays the title now, like a click on it in YouTube Music: in the
    /// playlist or, without one, followed by its radio.
    Open {
        id: String,
        playlist_id: Option<String>,
    },
    /// Also plays radios, mixes and albums.
    OpenPlaylist {
        id: String,
    },
    Enqueue {
        id: String,
        play_next: bool,
    },
    Jump {
        index: usize,
    },
    Remove {
        index: usize,
    },
    Move {
        from: usize,
        to: usize,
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
    SetLike {
        status: String,
    },
    SwitchRepeat,
    Shuffle,
    /// Brings up Pear's own window, e.g. to sign in.
    ShowWindow,
    LoadHome,
    LoadPlaylists,
    LoadPlaylist {
        id: String,
    },
    /// The page of an artist: their songs, albums and similar artists.
    LoadArtist {
        id: String,
    },
    /// The playlists that the title can be added to.
    LoadPlaylistChoices {
        id: String,
    },
    AddToPlaylist {
        id: String,
        playlist_id: String,
    },
}

/// Pear's answers, passed on to the interfaces.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum Content {
    Home {
        shelves: Vec<Shelf>,
    },
    Playlists {
        playlists: Vec<Card>,
        /// The ids, the most recently added first. Empty if unknown.
        newest: Vec<String>,
    },
    Playlist {
        id: String,
        tracks: Vec<Track>,
    },
    Artist {
        id: String,
        name: String,
        thumbnail: Option<String>,
        /// Their top songs, to be played
        songs_id: Option<String>,
        /// Their mix
        radio_id: Option<String>,
        shelves: Vec<Shelf>,
    },
    PlaylistChoices {
        id: String,
        choices: Vec<PlaylistChoice>,
    },
    AddedToPlaylist {
        id: String,
        playlist_id: String,
    },
}

/// From Pear to the daemon.
#[derive(Debug, PartialEq, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum PearMessage {
    State(PlayerState),
    Position {
        seconds: u64,
    },
    Error {
        message: String,
    },
    #[serde(untagged)]
    Content(Content),
}

/// From the daemon to the interfaces.
#[derive(Clone, Debug, PartialEq, Serialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum Message {
    /// Sent on connecting and whenever something but the position changes.
    State(PlayerState),
    Position {
        seconds: u64,
    },
    Results {
        query: String,
        kind: SearchKind,
        tracks: Vec<Track>,
    },
    /// Without a text if there are no lyrics.
    Lyrics {
        id: String,
        text: Option<String>,
    },
    Error {
        message: String,
    },
    #[serde(untagged)]
    Content(Content),
}

#[derive(Clone, Debug, Default, PartialEq, Serialize, Deserialize)]
pub struct PlayerState {
    /// Set by the daemon: whether Pear runs with the script.
    #[serde(default)]
    pub is_connected: bool,
    pub queue: Vec<Track>,
    pub current: Option<usize>,
    pub is_paused: bool,
    /// From choosing a title until it can be heard.
    pub is_loading: bool,
    pub duration: u64,
    pub volume: f64,
    /// `LIKE`, `DISLIKE` or `INDIFFERENT`.
    pub like_status: String,
    /// `NONE`, `ALL` or `ONE`.
    pub repeat_mode: String,
}

#[cfg(test)]
mod tests {
    use serde_json::json;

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
    fn passes_commands_on_unchanged() {
        for command in [
            json!({"command": "toggle_pause"}),
            json!({"command": "open", "id": "dQw4w9WgXcQ", "playlist_id": null}),
            json!({"command": "load_playlist", "id": "LM"}),
            json!({"command": "load_artist", "id": "UCpAJllxeRiu18lTgsKiSVmg"}),
            json!({"command": "move", "from": 3, "to": 1}),
            json!({"command": "enqueue", "id": "dQw4w9WgXcQ", "play_next": true}),
        ] {
            let request: Request = serde_json::from_value(command.clone()).unwrap();
            let Request::Pear(pear_command) = request else {
                panic!("{command} wasn't recognised");
            };
            assert_eq!(serde_json::to_value(pear_command).unwrap(), command);
        }
    }

    #[test]
    fn rejects_unknown_commands() {
        assert!(serde_json::from_str::<Request>(r#"{"command":"eval"}"#).is_err());
        assert!(serde_json::from_str::<Request>(r#"{"command":"jump","index":-1}"#).is_err());
    }

    #[test]
    fn passes_content_on_unchanged() {
        let content = json!({
            "type": "playlist_choices",
            "id": "dQw4w9WgXcQ",
            "choices": [{"id": "PL1", "title": "Mine", "contains_track": true}],
        });
        let message: PearMessage = serde_json::from_value(content.clone()).unwrap();
        let PearMessage::Content(answer) = message else {
            panic!("the content wasn't recognised");
        };
        let message = Message::Content(answer);
        assert_eq!(serde_json::to_value(message).unwrap(), content);
    }

    #[test]
    fn reads_the_state_from_pear() {
        let message = json!({
            "type": "state", "queue": [], "current": null, "is_paused": true,
            "is_loading": false, "duration": 214, "volume": 40,
            "like_status": "LIKE", "repeat_mode": "NONE",
        });
        let message: PearMessage = serde_json::from_value(message).unwrap();
        let PearMessage::State(state) = message else {
            panic!("the state wasn't recognised");
        };
        assert_eq!(state.duration, 214);
        assert!(!state.is_connected);
    }
}
