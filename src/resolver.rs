//! Stands in for yt-dlp when mpv looks up a track's streams, and looks them
//! up ahead of time.
//!
//! YouTube only makes most streams available some seconds after they were
//! looked up. yt-dlp passes that time on as `available_at` and mpv waits for
//! it. The answers are kept unchanged, so mpv still does; but for a track
//! that was prepared early enough, the time has already passed.
//!
//! Both ways run this program with yt-dlp's arguments. A lock per track makes
//! mpv wait for a lookup that is already running instead of starting another.

use std::collections::HashMap;
use std::fs::{self, DirBuilder, File};
use std::io::Write;
use std::os::unix::fs::DirBuilderExt;
use std::path::{Path, PathBuf};
use std::process::{Command, ExitCode, Stdio};
use std::sync::{Arc, Mutex, PoisonError};
use std::time::{Duration, Instant};

use anyhow::{Context, Result, ensure};
use tokio::sync::Semaphore;

use crate::track::{self, WATCH_URL};

const YT_DLP: &str = "yt-dlp";
pub const FORMAT: &str = "bestvideo+bestaudio/best";
// The stream URLs expire after about six hours.
const MAX_AGE: Duration = Duration::from_secs(60 * 60);
// Shorter than MAX_AGE, so that a track is looked up again before it expires.
const PREPARE_AGAIN_AFTER: Duration = Duration::from_secs(45 * 60);
// Each lookup is a process that needs more than a second of CPU time.
const MAX_LOOKUPS: usize = 3;
const ONLY_OWNER: u32 = 0o700;

/// Answers mpv like yt-dlp would.
pub fn run(arguments: &[String], directory: &Path) -> Result<ExitCode> {
    let id = arguments
        .last()
        .and_then(|url| url.strip_prefix(WATCH_URL))
        .filter(|id| track::is_video_id(id))
        .context("expected yt-dlp's arguments, ending with a video's URL")?;
    create_directory(directory)?;
    let lock = File::create(directory.join(format!("{id}.lock")))?;
    // Released when the file is closed, also if this process is killed.
    lock.lock()?;

    let answer_file = directory.join(format!("{id}.json"));
    if is_fresh(&answer_file) {
        std::io::stdout().write_all(&fs::read(&answer_file)?)?;
        return Ok(ExitCode::SUCCESS);
    }
    let output = Command::new(YT_DLP)
        .args(arguments)
        .stdin(Stdio::null())
        .stderr(Stdio::inherit())
        .output()
        .context("can't start yt-dlp, is it installed?")?;
    if !output.status.success() {
        return Ok(ExitCode::FAILURE);
    }
    remove_answers(directory, |file| !is_fresh(file))?;
    write_atomically(&answer_file, &output.stdout)?;
    std::io::stdout().write_all(&output.stdout)?;
    Ok(ExitCode::SUCCESS)
}

/// Forgets every answer, e.g. because a stream's URL no longer works.
pub fn clear(directory: &Path) -> Result<()> {
    create_directory(directory)?;
    remove_answers(directory, |_| true)
}

fn create_directory(directory: &Path) -> Result<()> {
    DirBuilder::new()
        .recursive(true)
        .mode(ONLY_OWNER)
        .create(directory)
        .context("can't create the directory for the streams")
}

fn is_fresh(file: &Path) -> bool {
    // A missing file isn't fresh, nor is one from the future.
    let modified = fs::metadata(file).and_then(|metadata| metadata.modified());
    let age = modified.ok().and_then(|time| time.elapsed().ok());
    age.is_some_and(|age| age < MAX_AGE)
}

/// The locks stay: removing one that is in use would allow a second lookup.
fn remove_answers(directory: &Path, is_unwanted: impl Fn(&Path) -> bool) -> Result<()> {
    for entry in fs::read_dir(directory)? {
        let file = entry?.path();
        let is_answer = file
            .extension()
            .is_some_and(|extension| extension == "json");
        if is_answer && is_unwanted(&file) {
            remove_if_present(&file)?;
        }
    }
    Ok(())
}

/// Another lookup may have removed the file in the meantime.
fn remove_if_present(file: &Path) -> Result<()> {
    match fs::remove_file(file) {
        Err(reason) if reason.kind() != std::io::ErrorKind::NotFound => Err(reason.into()),
        _ => Ok(()),
    }
}

fn write_atomically(file: &Path, content: &[u8]) -> Result<()> {
    let unfinished = file.with_extension("part");
    fs::write(&unfinished, content)?;
    fs::rename(&unfinished, file)?;
    Ok(())
}

/// Looks up streams in the background.
#[derive(Clone)]
pub struct Preparer {
    program: PathBuf,
    directory: PathBuf,
    lookups: Arc<Semaphore>,
    started: Arc<Mutex<HashMap<String, Instant>>>,
}

impl Preparer {
    pub fn new(program: PathBuf, directory: PathBuf) -> Self {
        Self {
            program,
            directory,
            lookups: Arc::new(Semaphore::new(MAX_LOOKUPS)),
            started: Arc::default(),
        }
    }

    pub fn prepare(&self, id: &str) {
        if !track::is_video_id(id) || !self.mark_started(id) {
            return;
        }
        let preparer = self.clone();
        let id = id.to_owned();
        tokio::spawn(async move {
            if let Err(reason) = preparer.look_up(&id).await {
                // mpv tries again by itself when the track is played.
                eprintln!("can't prepare {id}: {reason:#}");
                preparer.forget(&id);
            }
        });
    }

    pub fn clear(&self) -> Result<()> {
        self.started
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .clear();
        clear(&self.directory)
    }

    async fn look_up(&self, id: &str) -> Result<()> {
        let _permit = self.lookups.acquire().await?;
        let status = tokio::process::Command::new(&self.program)
            .args(yt_dlp_arguments(id))
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .kill_on_drop(true)
            .status()
            .await?;
        ensure!(status.success(), "yt-dlp failed");
        Ok(())
    }

    /// Returns false if the track was already prepared recently.
    fn mark_started(&self, id: &str) -> bool {
        let mut started = self.started.lock().unwrap_or_else(PoisonError::into_inner);
        started.retain(|_, time| time.elapsed() < PREPARE_AGAIN_AFTER);
        if started.contains_key(id) {
            return false;
        }
        started.insert(id.to_owned(), Instant::now());
        true
    }

    fn forget(&self, id: &str) {
        self.started
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .remove(id);
    }
}

/// The same as mpv's, whose script uses the answer.
fn yt_dlp_arguments(id: &str) -> Vec<String> {
    let url = format!("{WATCH_URL}{id}");
    [
        "--no-warnings",
        "-J",
        "--flat-playlist",
        "--sub-format",
        "ass/srt/best",
        "--format",
        FORMAT,
        "--ignore-config",
        "--sub-langs",
        "all",
        "--write-srt",
        "--no-playlist",
        "--",
        &url,
    ]
    .map(str::to_owned)
    .to_vec()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn temporary_directory(name: &str) -> PathBuf {
        let directory = std::env::temp_dir().join(format!("{name}-{}", std::process::id()));
        create_directory(&directory).unwrap();
        directory
    }

    #[test]
    fn clears_the_answers_but_not_the_locks() {
        let directory = temporary_directory("music-player-clear");
        let answer = directory.join("dQw4w9WgXcQ.json");
        let lock = directory.join("dQw4w9WgXcQ.lock");
        write_atomically(&answer, b"{}").unwrap();
        fs::write(&lock, "").unwrap();
        assert!(is_fresh(&answer));
        clear(&directory).unwrap();
        assert!(!is_fresh(&answer));
        assert!(lock.exists());
        fs::remove_dir_all(directory).unwrap();
    }

    #[test]
    fn rejects_other_urls() {
        let directory = std::env::temp_dir().join("music-player-unused");
        assert!(run(&["https://example.com".to_owned()], &directory).is_err());
        assert!(run(&[format!("{WATCH_URL}../../file")], &directory).is_err());
        assert!(run(&[], &directory).is_err());
    }

    #[test]
    fn prepares_a_track_once() {
        let preparer = Preparer::new(PathBuf::new(), PathBuf::new());
        assert!(preparer.mark_started("dQw4w9WgXcQ"));
        assert!(!preparer.mark_started("dQw4w9WgXcQ"));
        preparer.forget("dQw4w9WgXcQ");
        assert!(preparer.mark_started("dQw4w9WgXcQ"));
    }
}
