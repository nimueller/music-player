//! A playable title and the check that its id is safe to build a URL from.

use serde::{Deserialize, Serialize};

const VIDEO_ID_LENGTH: usize = 11;
pub const WATCH_URL: &str = "https://www.youtube.com/watch?v=";

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Track {
    pub id: String,
    pub title: String,
    pub artist: String,
    pub duration: String,
    pub thumbnail: Option<String>,
}

impl Track {
    /// Clients send tracks back to the daemon. Only a real video id may reach
    /// mpv, which would otherwise open any URL or local file.
    pub fn has_valid_id(&self) -> bool {
        is_video_id(&self.id)
    }

    pub fn url(&self) -> String {
        format!("{WATCH_URL}{}", self.id)
    }

    pub fn display_title(&self) -> String {
        if self.artist.is_empty() {
            return self.title.clone();
        }
        format!("{} - {}", self.artist, self.title)
    }
}

pub fn is_video_id(id: &str) -> bool {
    id.len() == VIDEO_ID_LENGTH && id.bytes().all(is_video_id_byte)
}

fn is_video_id_byte(byte: u8) -> bool {
    byte.is_ascii_alphanumeric() || byte == b'-' || byte == b'_'
}

#[cfg(test)]
pub fn sample(id: &str) -> Track {
    Track {
        id: id.to_owned(),
        title: "Title".to_owned(),
        artist: "Artist".to_owned(),
        duration: "3:34".to_owned(),
        thumbnail: None,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn accepts_video_ids() {
        assert!(sample("dQw4w9WgXcQ").has_valid_id());
        assert!(sample("i_Q88T1HI-w").has_valid_id());
    }

    #[test]
    fn rejects_paths_urls_and_options() {
        for id in [
            "",
            "/etc/passwd",
            "https://a.b",
            "dQw4w9WgXc&",
            "dQw4w9WgXcQQ",
        ] {
            assert!(!sample(id).has_valid_id(), "{id} was accepted");
        }
    }

    #[test]
    fn leaves_out_a_missing_artist() {
        let mut track = sample("dQw4w9WgXcQ");
        assert_eq!(track.display_title(), "Artist - Title");
        track.artist.clear();
        assert_eq!(track.display_title(), "Title");
    }
}
