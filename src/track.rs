//! Titles, playlists and the shelves of the home page and of artists.

use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Track {
    pub id: String,
    pub title: String,
    pub artist: String,
    /// The channel of the first artist, whose page can be shown
    #[serde(default)]
    pub artist_id: Option<String>,
    pub duration: String,
    pub thumbnail: Option<String>,
}

/// Something on the home page or a playlist in the library.
#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Card {
    pub kind: CardKind,
    pub id: String,
    pub title: String,
    pub subtitle: String,
    pub thumbnail: Option<String>,
    /// Whether its titles can be shown, not only played.
    pub can_browse: bool,
}

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum CardKind {
    Song,
    /// Also a radio, a mix or an album.
    Playlist,
    Artist,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct Shelf {
    pub title: String,
    pub tracks: Vec<Track>,
    pub cards: Vec<Card>,
}

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct PlaylistChoice {
    pub id: String,
    pub title: String,
    pub contains_track: bool,
}
