//! YouTube Music without an account: search and lyrics.

use std::collections::HashMap;

use anyhow::{Context, Result};
use reqwest::header::{COOKIE, HeaderMap, HeaderValue};
use serde_json::Value;
use tokio::sync::OnceCell;
use ytmapi_rs::auth::noauth::NoAuthToken;
use ytmapi_rs::common::{Thumbnail, VideoID, YoutubeID};
use ytmapi_rs::parse::{SearchResultSong, SearchResultVideo};
use ytmapi_rs::query::search::{FilteredSearch, SongsFilter, VideosFilter};
use ytmapi_rs::query::{Query, SearchQuery};
use ytmapi_rs::{Client, YtMusic, YtMusicBuilder};

use crate::protocol::SearchKind;
use crate::track::Track;

// In the EU, YouTube redirects requests without an answer to its cookie
// question to a consent page, which the library can't read. This generic
// answer belongs to no account; ytmusicapi sends the same one.
const CONSENT_COOKIE: &str = "SOCS=CAI";
// The response headers exceed reqwest's default limit of 16 KiB.
const MAX_HEADER_BYTES: u32 = 64 * 1024;
// Artists' channels; other links in a result lead to its album.
const CHANNEL_PREFIX: &str = "UC";

/// Connects on the first request, so the daemon also starts offline.
#[derive(Default)]
pub struct Catalog {
    session: OnceCell<YtMusic<NoAuthToken>>,
}

impl Catalog {
    pub async fn search(&self, query: &str, kind: SearchKind) -> Result<Vec<Track>> {
        let (mut tracks, json) = match kind {
            SearchKind::Songs => {
                let query = SearchQuery::<FilteredSearch<SongsFilter>>::from(query);
                let (songs, json) = self.query(query).await?;
                (
                    songs.into_iter().map(track_from_song).collect::<Vec<_>>(),
                    json,
                )
            }
            SearchKind::Videos => {
                let query = SearchQuery::<FilteredSearch<VideosFilter>>::from(query);
                let (videos, json) = self.query(query).await?;
                (
                    videos.into_iter().filter_map(track_from_video).collect(),
                    json,
                )
            }
        };
        let artist_ids = artist_ids(&json);
        for track in &mut tracks {
            track.artist_id = artist_ids.get(&track.id).cloned();
        }
        Ok(tracks)
    }

    /// Also returns the answer as JSON: the library doesn't read the artists'
    /// channels.
    async fn query<Q: Query<NoAuthToken>>(&self, query: Q) -> Result<(Q::Output, Value)> {
        let session = self.session().await?;
        let raw = session.raw_json_query::<Q>(&query).await?;
        let json = serde_json::from_str(&raw)?;
        let output = ytmapi_rs::process_json::<Q, NoAuthToken>(raw, &query)?;
        Ok((output, json))
    }

    pub async fn lyrics(&self, id: &str) -> Result<String> {
        let session = self.session().await?;
        let lyrics_id = session.get_lyrics_id(VideoID::from_raw(id)).await?;
        let lyrics = session.get_lyrics(lyrics_id).await?;
        Ok(lyrics.lyrics)
    }

    async fn session(&self) -> Result<&YtMusic<NoAuthToken>> {
        self.session
            .get_or_try_init(connect)
            .await
            .context("can't connect to YouTube Music")
    }
}

async fn connect() -> Result<YtMusic<NoAuthToken>> {
    let mut headers = HeaderMap::new();
    headers.insert(COOKIE, HeaderValue::from_static(CONSENT_COOKIE));
    let http_client = reqwest::Client::builder()
        .default_headers(headers)
        .http2_max_header_list_size(MAX_HEADER_BYTES)
        .build()?;
    let client = Client::new_from_reqwest_client(http_client);
    let session = YtMusicBuilder::new_with_client(client).build().await?;
    Ok(session)
}

fn track_from_song(song: SearchResultSong) -> Track {
    Track {
        id: song.video_id.get_raw().to_owned(),
        title: song.title,
        artist: song.artist,
        artist_id: None,
        duration: song.duration,
        thumbnail: largest_thumbnail(&song.thumbnails),
    }
}

/// Podcast episodes among the videos are left out.
fn track_from_video(video: SearchResultVideo) -> Option<Track> {
    let SearchResultVideo::Video {
        title,
        channel_name,
        video_id,
        length,
        thumbnails,
        ..
    } = video
    else {
        return None;
    };
    Some(Track {
        id: video_id.get_raw().to_owned(),
        title,
        artist: channel_name,
        artist_id: None,
        duration: length,
        thumbnail: largest_thumbnail(&thumbnails),
    })
}

fn largest_thumbnail(thumbnails: &[Thumbnail]) -> Option<String> {
    let largest = thumbnails.iter().max_by_key(|thumbnail| thumbnail.width)?;
    Some(largest.url.clone())
}

/// The channel of each result's first artist, by the id of its title.
fn artist_ids(json: &Value) -> HashMap<String, String> {
    let mut renderers = Vec::new();
    find_all(json, "musicResponsiveListItemRenderer", &mut renderers);
    renderers
        .into_iter()
        .filter_map(|renderer| {
            let id = renderer.pointer("/playlistItemData/videoId")?.as_str()?;
            let channel = first_channel(renderer.get("flexColumns")?)?;
            Some((id.to_owned(), channel.to_owned()))
        })
        .collect()
}

fn first_channel(value: &Value) -> Option<&str> {
    let mut ids = Vec::new();
    find_all(value, "browseId", &mut ids);
    ids.into_iter()
        .filter_map(Value::as_str)
        .find(|id| id.starts_with(CHANNEL_PREFIX))
}

/// The values of all keys with the name, not looking into them
fn find_all<'a>(value: &'a Value, name: &str, found: &mut Vec<&'a Value>) {
    match value {
        Value::Object(object) => {
            for (key, child) in object {
                if key == name {
                    found.push(child);
                } else {
                    find_all(child, name, found);
                }
            }
        }
        Value::Array(array) => {
            for child in array {
                find_all(child, name, found);
            }
        }
        _ => {}
    }
}

#[cfg(test)]
mod tests {
    use serde_json::json;

    use super::*;

    #[test]
    fn finds_the_first_artist_of_each_result() {
        let run = |text: &str, id: &str| json!({"text": text, "navigationEndpoint": {"browseEndpoint": {"browseId": id}}});
        let result = |video: &str, runs: Vec<Value>| {
            json!({"musicResponsiveListItemRenderer": {
                "playlistItemData": {"videoId": video},
                "flexColumns": [
                    {"text": {"runs": [{"text": "A song"}]}},
                    {"text": {"runs": runs}},
                ],
            }})
        };
        let json = json!({"contents": [
            result("aaaaaaaaaaa", vec![run("An album", "MPREb_1"), run("First", "UC1"), run("Second", "UC2")]),
            result("bbbbbbbbbbb", vec![json!({"text": "Without a channel"})]),
        ]});
        let ids = artist_ids(&json);
        assert_eq!(ids.get("aaaaaaaaaaa").map(String::as_str), Some("UC1"));
        assert!(!ids.contains_key("bbbbbbbbbbb"));
    }
}
