//! Starts mpv and talks to it over its JSON socket.

use std::path::{Path, PathBuf};
use std::process::Stdio;
use std::time::Duration;

use anyhow::{Context, Result, bail};
use serde::Deserialize;
use serde_json::{Value, json};
use tokio::io::{AsyncBufReadExt, AsyncWriteExt, BufReader, Lines};
use tokio::net::UnixStream;
use tokio::net::unix::{OwnedReadHalf, OwnedWriteHalf};
use tokio::process::{Child, Command};
use tokio::time::sleep;

use crate::resolver;
use crate::track::Track;

const START_ATTEMPTS: u32 = 100;
const START_RETRY_DELAY: Duration = Duration::from_millis(50);
// Arch's mpv-mpris. mpv doesn't load it by itself because of --no-config.
const MPRIS_SCRIPT: &str = "/usr/lib/mpv-mpris/mpris.so";
// Extra options separated by spaces, e.g. "--vo=null --ao=null" for tests.
const EXTRA_OPTIONS_VARIABLE: &str = "MUSIC_PLAYER_MPV_OPTIONS";

const OPTIONS: &[&str] = &[
    "--no-config",
    "--no-terminal",
    "--idle=yes",
    "--force-window=no",
    "--hwdec=auto-safe",
    "--gapless-audio=weak",
    "--title=${media-title}",
    "--wayland-app-id=music-player-video",
    // The video stream is only opened once the video is shown.
    "--vid=no",
    "--ytdl-raw-options=ignore-config=",
];

// By default, these end mpv and with it the music. They only hide the video.
const CLOSING_KEYS: &[&str] = &["CLOSE_WIN", "q", "Q", "POWER", "STOP"];

pub const OBSERVED_PROPERTIES: &[&str] = &[
    "playlist-pos",
    "time-pos",
    "pause",
    "duration",
    "volume",
    "vid",
    "idle-active",
];

#[derive(Debug, PartialEq)]
pub enum MpvEvent {
    Property { name: String, value: Value },
    Loading,
    Loaded,
    PlaybackFailed { reason: String },
    CommandFailed { reason: String },
}

#[derive(Deserialize)]
struct RawMessage {
    event: Option<String>,
    name: Option<String>,
    #[serde(default)]
    data: Value,
    reason: Option<String>,
    file_error: Option<String>,
    error: Option<String>,
}

pub struct MpvCommands {
    writer: OwnedWriteHalf,
}

pub struct MpvEvents {
    lines: Lines<BufReader<OwnedReadHalf>>,
}

/// mpv ends together with the returned process handle.
pub async fn start(
    socket: &Path,
    resolver_program: &Path,
) -> Result<(Child, MpvCommands, MpvEvents)> {
    remove_stale_socket(socket)?;
    let mut process = spawn(socket, resolver_program)?;
    let stream = connect(socket, &mut process).await?;
    let (reader, writer) = stream.into_split();
    let mut commands = MpvCommands { writer };
    for (index, property) in OBSERVED_PROPERTIES.iter().enumerate() {
        commands
            .send(json!(["observe_property", index + 1, property]))
            .await?;
    }
    for key in CLOSING_KEYS {
        commands.send(json!(["keybind", key, "set vid no"])).await?;
    }
    let events = MpvEvents {
        lines: BufReader::new(reader).lines(),
    };
    Ok((process, commands, events))
}

fn remove_stale_socket(socket: &Path) -> Result<()> {
    if socket.exists() {
        std::fs::remove_file(socket).context("can't remove mpv's old socket")?;
    }
    Ok(())
}

fn spawn(socket: &Path, resolver_program: &Path) -> Result<Child> {
    let mut command = Command::new("mpv");
    command.args(OPTIONS);
    command.arg(format!("--input-ipc-server={}", socket.display()));
    command.arg(format!("--ytdl-format={}", resolver::FORMAT));
    command.arg(format!(
        "--script-opts-append=ytdl_hook-ytdl_path={}",
        resolver_program.display()
    ));
    if PathBuf::from(MPRIS_SCRIPT).exists() {
        command.arg(format!("--script={MPRIS_SCRIPT}"));
    }
    let extra_options = std::env::var(EXTRA_OPTIONS_VARIABLE).unwrap_or_default();
    command.args(extra_options.split_whitespace());
    command.stdin(Stdio::null());
    command.kill_on_drop(true);
    command.spawn().context("can't start mpv, is it installed?")
}

async fn connect(socket: &Path, process: &mut Child) -> Result<UnixStream> {
    for _ in 0..START_ATTEMPTS {
        if let Some(status) = process.try_wait()? {
            bail!("mpv stopped while starting: {status}");
        }
        // Fails until mpv has created its socket.
        if let Ok(stream) = UnixStream::connect(socket).await {
            return Ok(stream);
        }
        sleep(START_RETRY_DELAY).await;
    }
    bail!("mpv didn't open its socket in time")
}

impl MpvCommands {
    /// Plays the track now and drops the rest of the playlist.
    pub async fn replace(&mut self, track: &Track) -> Result<()> {
        self.load(track, "replace").await?;
        self.set("pause", json!(false)).await
    }

    /// Starts playing when mpv is idle.
    pub async fn append(&mut self, track: &Track) -> Result<()> {
        self.load(track, "append-play").await
    }

    pub async fn set(&mut self, property: &str, value: Value) -> Result<()> {
        self.send(json!(["set_property", property, value])).await
    }

    pub async fn send(&mut self, command: Value) -> Result<()> {
        let mut line = json!({ "command": command }).to_string();
        line.push('\n');
        self.writer
            .write_all(line.as_bytes())
            .await
            .context("lost the connection to mpv")
    }

    async fn load(&mut self, track: &Track, flags: &str) -> Result<()> {
        // Named arguments: the title is data, so no character in it can
        // become another mpv option.
        self.send(json!({
            "name": "loadfile",
            "url": track.url(),
            "flags": flags,
            "options": { "force-media-title": track.display_title() },
        }))
        .await
    }
}

impl MpvEvents {
    pub async fn next(&mut self) -> Result<MpvEvent> {
        loop {
            let line = self.lines.next_line().await?.context("mpv was closed")?;
            if let Some(event) = parse(&line)? {
                return Ok(event);
            }
        }
    }
}

fn parse(line: &str) -> Result<Option<MpvEvent>> {
    let raw: RawMessage = serde_json::from_str(line).context("unexpected message from mpv")?;
    let event = match raw.event.as_deref() {
        Some("property-change") => raw.name.map(|name| MpvEvent::Property {
            name,
            value: raw.data,
        }),
        Some("end-file") if raw.reason.as_deref() == Some("error") => {
            let reason = raw.file_error.unwrap_or_else(|| "unknown error".to_owned());
            Some(MpvEvent::PlaybackFailed { reason })
        }
        Some("start-file") => Some(MpvEvent::Loading),
        Some("playback-restart") => Some(MpvEvent::Loaded),
        Some(_) => None,
        None => raw
            .error
            .filter(|error| error != "success")
            .map(|reason| MpvEvent::CommandFailed { reason }),
    };
    Ok(event)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_a_changed_property() {
        let line = r#"{"event":"property-change","id":1,"name":"pause","data":true}"#;
        let expected = MpvEvent::Property {
            name: "pause".to_owned(),
            value: json!(true),
        };
        assert_eq!(parse(line).unwrap(), Some(expected));
    }

    #[test]
    fn reads_an_unavailable_property_as_null() {
        let line = r#"{"event":"property-change","id":1,"name":"duration"}"#;
        let expected = MpvEvent::Property {
            name: "duration".to_owned(),
            value: Value::Null,
        };
        assert_eq!(parse(line).unwrap(), Some(expected));
    }

    #[test]
    fn reports_only_failed_playback() {
        let failed = r#"{"event":"end-file","reason":"error","file_error":"loading failed"}"#;
        let expected = MpvEvent::PlaybackFailed {
            reason: "loading failed".to_owned(),
        };
        assert_eq!(parse(failed).unwrap(), Some(expected));
        let ended = r#"{"event":"end-file","reason":"eof"}"#;
        assert_eq!(parse(ended).unwrap(), None);
    }

    #[test]
    fn reports_only_failed_commands() {
        assert_eq!(
            parse(r#"{"request_id":0,"error":"success"}"#).unwrap(),
            None
        );
        let expected = MpvEvent::CommandFailed {
            reason: "invalid parameter".to_owned(),
        };
        let failed = r#"{"request_id":0,"error":"invalid parameter"}"#;
        assert_eq!(parse(failed).unwrap(), Some(expected));
    }
}
