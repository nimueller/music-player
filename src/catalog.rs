//! YouTube Music without an account: search, radio and lyrics.

use anyhow::{Context, Result};
use reqwest::header::{COOKIE, HeaderMap, HeaderValue};
use tokio::sync::OnceCell;
use ytmapi_rs::auth::noauth::NoAuthToken;
use ytmapi_rs::common::{Thumbnail, VideoID, YoutubeID};
use ytmapi_rs::parse::{SearchResultSong, SearchResultVideo, WatchPlaylistTrack};
use ytmapi_rs::{Client, YtMusic, YtMusicBuilder};

use crate::protocol::SearchKind;
use crate::track::Track;

// In the EU, YouTube redirects requests without an answer to its cookie
// question to a consent page, which the library can't read. This generic
// answer belongs to no account; ytmusicapi sends the same one.
const CONSENT_COOKIE: &str = "SOCS=CAI";
// The response headers exceed reqwest's default limit of 16 KiB.
const MAX_HEADER_BYTES: u32 = 64 * 1024;

/// Connects on the first request, so the daemon also starts offline.
#[derive(Default)]
pub struct Catalog {
    session: OnceCell<YtMusic<NoAuthToken>>,
}

impl Catalog {
    pub async fn search(&self, query: &str, kind: SearchKind) -> Result<Vec<Track>> {
        let session = self.session().await?;
        match kind {
            SearchKind::Songs => {
                let songs = session.search_songs(query).await?;
                Ok(songs.into_iter().map(track_from_song).collect())
            }
            SearchKind::Videos => {
                let videos = session.search_videos(query).await?;
                Ok(videos.into_iter().filter_map(track_from_video).collect())
            }
        }
    }

    pub async fn radio(&self, id: &str) -> Result<Vec<Track>> {
        let session = self.session().await?;
        let tracks = session
            .get_watch_playlist_from_video_id(VideoID::from_raw(id))
            .await?;
        Ok(tracks.into_iter().map(track_from_radio).collect())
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
        duration: length,
        thumbnail: largest_thumbnail(&thumbnails),
    })
}

fn track_from_radio(track: WatchPlaylistTrack) -> Track {
    Track {
        id: track.video_id.get_raw().to_owned(),
        title: track.title,
        artist: track.author,
        duration: track.duration,
        thumbnail: largest_thumbnail(&track.thumbnails),
    }
}

fn largest_thumbnail(thumbnails: &[Thumbnail]) -> Option<String> {
    let largest = thumbnails.iter().max_by_key(|thumbnail| thumbnail.width)?;
    Some(largest.url.clone())
}
