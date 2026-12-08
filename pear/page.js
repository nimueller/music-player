// Runs in the YouTube Music page. It uses the page's internals the same way as
// Pear does, so an update of YouTube Music can break it. main.js has checked
// the commands and their arguments.

window.musicPlayer ??= (() => {
    // How long a chosen title may take to start before it stops counting as
    // loading, e.g. because YouTube plays another version of it.
    const LOADING_TIMEOUT = 10000;
    // With the id of a title, the playlist of its radio
    const RADIO_PREFIX = "RDAMVM";
    const PLAYING = 1;
    const BUFFERING = 3;
    // The whole state is read again after this time without any change, in
    // case YouTube Music has changed something without an event.
    const HEARTBEAT = 5000;
    const STATE_EVENTS = [
        "play",
        "pause",
        "playing",
        "waiting",
        "ended",
        "durationchange",
        "volumechange",
    ];
    const LIKE_ATTRIBUTE = "like-status";

    let chosenAt = null;
    let chosenId = null;

    // What nextChange() has to report, and who waits for it
    let hasStateChanged = true;
    let wasLoading = false;
    let reportedPosition = -1;
    let waiting = [];
    let heartbeatTimer = null;
    let observedStore = null;
    let observedPlayer = null;
    let knownQueue = null;
    let knownVolume = null;

    const find = (selector) => {
        const element = document.querySelector(selector);
        if (element === null) {
            throw new Error("YouTube Music isn't ready");
        }
        return element;
    };
    const queueState = () => document.querySelector("#queue")?.queue?.store?.store?.getState().queue;
    const queueItems = () => queueState()?.items ?? [];
    const textOf = (text) => (text?.runs ?? []).map((run) => run.text).join("");
    const artistIdOf = (text) => window.musicPlayerContent.artistIdOf(text);

    // During gapless playback, YouTube Music appends the next title to the same
    // video, whose time and duration then count from the first title on. The
    // player's own ones belong to the current title.
    function playerTimes() {
        const player = document.querySelector("#movie_player");
        const video = document.querySelector("video");
        const time = player?.getCurrentTime?.() ?? video?.currentTime;
        const duration = player?.getDuration?.() ?? video?.duration;
        return {
            time: Number.isFinite(time) ? time : 0,
            duration: Number.isFinite(duration) ? duration : 0,
        };
    }

    function rendererOf(item) {
        const wrapped = item.playlistPanelVideoWrapperRenderer?.primaryRenderer;
        return item.playlistPanelVideoRenderer ?? wrapped?.playlistPanelVideoRenderer;
    }

    // An unknown kind of entry stays in the list, so the indexes still match.
    function trackOf(item) {
        const renderer = rendererOf(item);
        return {
            id: renderer?.videoId ?? "",
            title: textOf(renderer?.title),
            artist: textOf(renderer?.shortBylineText),
            // Only the long one links to the artist.
            artist_id: artistIdOf(renderer?.longBylineText),
            duration: textOf(renderer?.lengthText),
            thumbnail: renderer?.thumbnail?.thumbnails?.at(-1)?.url ?? null,
        };
    }

    function choose(id) {
        chosenId = id;
        chosenAt = Date.now();
        markStateChanged();
        setTimeout(markStateChanged, LOADING_TIMEOUT + 1);
    }

    function isLoading(player) {
        const playerState = player?.getPlayerState?.();
        if (chosenId === null) {
            return playerState === BUFFERING;
        }
        const isChosen = player?.getVideoData?.().video_id === chosenId;
        const hasStarted = isChosen && playerState === PLAYING && playerTimes().time > 0;
        if (hasStarted || Date.now() - chosenAt > LOADING_TIMEOUT) {
            chosenId = null;
            return false;
        }
        return true;
    }

    // The player's own volume isn't linear to the sliders', and there are two of
    // them: the page's state has the value that both show.
    function volumePercent() {
        const playerState = document.querySelector("ytmusic-player-bar")?.getState?.().player;
        return playerState?.volume ?? document.querySelector("#volume-slider")?.value ?? 0;
    }

    function readState() {
        const player = document.querySelector("#movie_player");
        const video = document.querySelector("video");
        const items = queueItems();
        const current = items.findIndex((item) => rendererOf(item)?.selected === true);
        wasLoading = isLoading(player);
        knownQueue = queueState();
        knownVolume = volumePercent();
        return {
            queue: items.map(trackOf),
            current: current === -1 ? null : current,
            is_paused: video?.paused ?? true,
            is_loading: wasLoading,
            duration: Math.floor(playerTimes().duration),
            volume: knownVolume,
            like_status: document.querySelector("#like-button-renderer")?.likeStatus ?? "INDIFFERENT",
            repeat_mode: queueState()?.repeatMode ?? "NONE",
        };
    }

    const currentPosition = () => Math.floor(playerTimes().time);

    function takeChange() {
        const state = hasStateChanged ? readState() : null;
        hasStateChanged = false;
        reportedPosition = currentPosition();
        return { state, position: reportedPosition };
    }

    function report() {
        if (waiting.length === 0) {
            return;
        }
        clearTimeout(heartbeatTimer);
        const change = takeChange();
        const answers = waiting;
        waiting = [];
        for (const answer of answers) {
            answer(change);
        }
    }

    function markStateChanged() {
        hasStateChanged = true;
        report();
    }

    function checkStore() {
        if (queueState() !== knownQueue || volumePercent() !== knownVolume) {
            markStateChanged();
        }
    }

    // Several times per second while playing
    function handleTime() {
        if (wasLoading) {
            markStateChanged();
        } else if (currentPosition() !== reportedPosition) {
            checkStore();
            report();
        }
    }

    // They don't exist from the start, and may be replaced.
    function observePlayer() {
        const store = document.querySelector("#queue")?.queue?.store?.store;
        if (store !== undefined && store !== observedStore) {
            observedStore = store;
            store.subscribe?.(checkStore);
        }
        const player = document.querySelector("#movie_player");
        if (player?.addEventListener !== undefined && player !== observedPlayer) {
            observedPlayer = player;
            player.addEventListener("onStateChange", markStateChanged);
        }
    }

    function observeLikes() {
        const observer = new MutationObserver((changes) => {
            if (changes.some((change) => change.target.id === "like-button-renderer")) {
                markStateChanged();
            }
        });
        const options = { subtree: true, attributes: true, attributeFilter: [LIKE_ATTRIBUTE] };
        observer.observe(document.documentElement, options);
    }

    function snapshot() {
        observePlayer();
        hasStateChanged = true;
        return takeChange();
    }

    // Answers at once if something has changed since the last answer.
    function nextChange() {
        observePlayer();
        if (hasStateChanged || currentPosition() !== reportedPosition) {
            return takeChange();
        }
        return new Promise((resolve) => {
            waiting.push(resolve);
            clearTimeout(heartbeatTimer);
            heartbeatTimer = setTimeout(markStateChanged, HEARTBEAT);
        });
    }

    function navigate(endpoint) {
        const event = new CustomEvent("yt-navigate", {
            bubbles: true,
            composed: true,
            detail: { endpoint },
        });
        find("ytmusic-app").dispatchEvent(event);
    }

    // Outside of a playlist with its radio: the title would be the only one in
    // the queue.
    function open({ id, playlist_id }) {
        choose(id);
        const playlistId = playlist_id ?? RADIO_PREFIX + id;
        navigate({ watchEndpoint: { videoId: id, playlistId } });
    }

    function openPlaylist({ id }) {
        navigate({ watchPlaylistEndpoint: { playlistId: id } });
    }

    async function enqueue({ id, play_next }) {
        if (queueItems().length === 0) {
            open({ id, playlist_id: null });
            return;
        }
        const response = await find("ytmusic-app").networkManager.fetch("/music/get_queue", {
            queueContextParams: queueState().queueContextParams,
            queueInsertPosition: play_next ? "INSERT_AFTER_CURRENT_VIDEO" : "INSERT_AT_END",
            videoIds: [id],
        });
        const added = (response?.queueDatas ?? []).map((data) => data.content).filter(Boolean);
        if (added.length === 0) {
            throw new Error("YouTube Music didn't return the title");
        }
        // The queue may have changed during the request.
        const items = queueItems();
        const current = items.findIndex((item) => rendererOf(item)?.selected === true);
        find("#queue").dispatch({
            type: "ADD_ITEMS",
            payload: {
                nextQueueItemId: queueState().nextQueueItemId,
                index: play_next && current !== -1 ? current + 1 : items.length,
                items: added,
                shuffleEnabled: false,
                shouldAssignIds: true,
            },
        });
    }

    function checkIndex(index) {
        if (index >= queueItems().length) {
            throw new Error("the queue has changed");
        }
    }

    function jump({ index }) {
        checkIndex(index);
        choose(trackOf(queueItems()[index]).id);
        find("#queue").dispatch({ type: "SET_INDEX", payload: index });
    }

    function remove({ index }) {
        checkIndex(index);
        find("#queue").dispatch({ type: "REMOVE_ITEM", payload: index });
    }

    function move({ from, to }) {
        checkIndex(from);
        checkIndex(to);
        find("#queue").dispatch({ type: "MOVE_ITEM", payload: { fromIndex: from, toIndex: to } });
    }

    function togglePause() {
        const player = find("#movie_player");
        if (find("video").paused) {
            player.playVideo();
        } else {
            player.pauseVideo();
        }
    }

    const commands = {
        ...window.musicPlayerContent.commands,
        open,
        open_playlist: openPlaylist,
        enqueue,
        jump,
        remove,
        move,
        toggle_pause: togglePause,
        next: () => find(".next-button.ytmusic-player-bar").click(),
        previous: () => find(".previous-button.ytmusic-player-bar").click(),
        seek: ({ seconds }) => find("#movie_player").seekTo(seconds),
        set_volume: ({ percent }) => find("ytmusic-player-bar").updateVolume(percent),
        set_like: ({ status }) => find("#like-button-renderer").updateLikeStatus(status),
        switch_repeat: () => find("ytmusic-player-bar").onRepeatButtonClick(),
        shuffle: () => find("ytmusic-player-bar").queue.shuffle(),
    };

    // Only the content's answers are passed on: other results, e.g. the page's
    // own objects, can't be.
    async function run(request) {
        const result = await commands[request.command](request);
        markStateChanged();
        const isContent = Object.hasOwn(window.musicPlayerContent.commands, request.command);
        return isContent ? result : null;
    }

    // Media events don't bubble, but can be captured.
    for (const name of STATE_EVENTS) {
        document.addEventListener(name, markStateChanged, true);
    }
    document.addEventListener("timeupdate", handleTime, true);
    document.addEventListener("seeked", handleTime, true);
    observeLikes();

    return Object.freeze({ snapshot, nextChange, run });
})();
