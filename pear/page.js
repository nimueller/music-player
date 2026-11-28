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

    let chosenAt = null;
    let chosenId = null;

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
            duration: textOf(renderer?.lengthText),
            thumbnail: renderer?.thumbnail?.thumbnails?.at(-1)?.url ?? null,
        };
    }

    function choose(id) {
        chosenId = id;
        chosenAt = Date.now();
    }

    function isLoading(player, video) {
        const playerState = player?.getPlayerState?.();
        if (chosenId === null) {
            return playerState === BUFFERING;
        }
        const isChosen = player?.getVideoData?.().video_id === chosenId;
        const hasStarted = isChosen && playerState === PLAYING && video?.currentTime > 0;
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

    function snapshot() {
        const player = document.querySelector("#movie_player");
        const video = document.querySelector("video");
        const items = queueItems();
        const current = items.findIndex((item) => rendererOf(item)?.selected === true);
        const duration = video?.duration;
        const state = {
            queue: items.map(trackOf),
            current: current === -1 ? null : current,
            is_paused: video?.paused ?? true,
            is_loading: isLoading(player, video),
            duration: Number.isFinite(duration) ? Math.floor(duration) : 0,
            volume: volumePercent(),
            like_status: document.querySelector("#like-button-renderer")?.likeStatus ?? "INDIFFERENT",
            repeat_mode: queueState()?.repeatMode ?? "NONE",
        };
        return { state, position: Math.floor(video?.currentTime ?? 0) };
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
        ...window.musicPlayerContent,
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
        const isContent = Object.hasOwn(window.musicPlayerContent, request.command);
        return isContent ? result : null;
    }

    return Object.freeze({ snapshot, run });
})();
