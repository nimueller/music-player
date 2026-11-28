//! How mpv's properties change the state that clients see.

use serde_json::Value;

use crate::protocol::{Message, PlayerState};
use crate::track::Track;

/// The state, and the last position that clients were told.
#[derive(Default)]
pub struct Playback {
    pub state: PlayerState,
    position: Option<u64>,
}

impl Playback {
    /// Returns what clients have to be told, if anything.
    pub fn apply(&mut self, property: &str, value: &Value) -> Option<Message> {
        if property == "time-pos" {
            return self.apply_position(value);
        }
        let previous = self.state.clone();
        self.apply_to_state(property, value);
        if self.state == previous {
            return None;
        }
        Some(Message::State(self.state.clone()))
    }

    pub fn set_loading(&mut self, is_loading: bool) -> Option<Message> {
        if self.state.is_loading == is_loading {
            return None;
        }
        self.state.is_loading = is_loading;
        Some(Message::State(self.state.clone()))
    }

    /// The track that plays after the current one.
    pub fn next_track(&self) -> Option<&Track> {
        self.state.queue.get(self.state.current? + 1)
    }

    /// mpv reports the position many times per second; clients show seconds.
    fn apply_position(&mut self, value: &Value) -> Option<Message> {
        let position = value.as_f64().map(|seconds| seconds.max(0.0) as u64);
        if position == self.position {
            return None;
        }
        self.position = position;
        position.map(|seconds| Message::Position { seconds })
    }

    fn apply_to_state(&mut self, property: &str, value: &Value) {
        let state = &mut self.state;
        match property {
            "playlist-pos" => state.current = queue_index(value, state.queue.len()),
            "pause" => state.is_paused = value.as_bool().unwrap_or(false),
            "duration" => state.duration = value.as_f64().unwrap_or(0.0),
            "volume" => state.volume = value.as_f64().unwrap_or(0.0),
            // Only this ends the loading when nothing is left to play: a file
            // also ends when the next one is about to load.
            "idle-active" if value.as_bool() == Some(true) => state.is_loading = false,
            // A track number while the video is shown, otherwise false.
            "vid" => state.is_video_visible = value.is_number(),
            _ => {}
        }
    }
}

/// mpv reports -1 when nothing is playing.
fn queue_index(value: &Value, queue_length: usize) -> Option<usize> {
    let index = usize::try_from(value.as_i64()?).ok()?;
    (index < queue_length).then_some(index)
}

#[cfg(test)]
mod tests {
    use serde_json::json;

    use super::*;
    use crate::track::sample;

    #[test]
    fn reports_each_second_once() {
        let mut playback = Playback::default();
        let first = playback.apply("time-pos", &json!(1.1));
        assert_eq!(first, Some(Message::Position { seconds: 1 }));
        assert_eq!(playback.apply("time-pos", &json!(1.9)), None);
        let second = playback.apply("time-pos", &json!(2.0));
        assert_eq!(second, Some(Message::Position { seconds: 2 }));
    }

    #[test]
    fn ignores_positions_outside_the_queue() {
        let mut playback = Playback::default();
        playback.state.queue.push(sample("dQw4w9WgXcQ"));
        playback.apply("playlist-pos", &json!(0));
        assert_eq!(playback.state.current, Some(0));
        playback.apply("playlist-pos", &json!(5));
        assert_eq!(playback.state.current, None);
        playback.apply("playlist-pos", &json!(-1));
        assert_eq!(playback.state.current, None);
    }

    #[test]
    fn reports_a_state_only_when_it_changes() {
        let mut playback = Playback::default();
        assert!(playback.apply("pause", &json!(true)).is_some());
        assert_eq!(playback.apply("pause", &json!(true)), None);
    }

    #[test]
    fn knows_the_next_track() {
        let mut playback = Playback::default();
        playback.state.queue = vec![sample("dQw4w9WgXcQ"), sample("i_Q88T1HI_w")];
        assert_eq!(playback.next_track(), None);
        playback.state.current = Some(0);
        assert_eq!(playback.next_track(), Some(&sample("i_Q88T1HI_w")));
        playback.state.current = Some(1);
        assert_eq!(playback.next_track(), None);
    }

    #[test]
    fn stops_loading_when_idle() {
        let mut playback = Playback::default();
        playback.set_loading(true);
        playback.apply("idle-active", &json!(false));
        assert!(playback.state.is_loading);
        playback.apply("idle-active", &json!(true));
        assert!(!playback.state.is_loading);
    }

    #[test]
    fn reports_loading_once() {
        let mut playback = Playback::default();
        assert!(playback.set_loading(true).is_some());
        assert_eq!(playback.set_loading(true), None);
    }

    #[test]
    fn knows_whether_the_video_is_shown() {
        let mut playback = Playback::default();
        playback.apply("vid", &json!(1));
        assert!(playback.state.is_video_visible);
        playback.apply("vid", &json!(false));
        assert!(!playback.state.is_video_visible);
    }
}
