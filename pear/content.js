// Runs in the YouTube Music page: the home page, playlists, artists and adding
// to playlists.
// The page's own requests are signed in, so this needs no cookies. Renderers
// are searched by name instead of by their whole path, which changes more
// often.

window.musicPlayerContent ??= (() => {
    const HOME = "FEmusic_home";
    const LIBRARY_PLAYLISTS = "FEmusic_liked_playlists";
    // The library sorted by when something was added, as ytmusicapi has it
    const RECENTLY_ADDED = "ggMGKgQIABAB";
    const PLAYLIST_PREFIX = "VL";
    // The channels of artists, and the playlists of albums
    const CHANNEL_PREFIX = "UC";
    const ALBUM_PREFIX = "OLAK5uy_";
    const SEPARATOR = " • ";
    const MAX_HOME_PAGES = 4;
    // 100 titles each
    const MAX_PLAYLIST_PAGES = 20;
    const READY_TIMEOUT = 8000;
    const READY_INTERVAL = 100;

    const textOf = (text) => text?.simpleText ?? (text?.runs ?? []).map((run) => run.text).join("");
    const sleep = (milliseconds) => new Promise((resolve) => setTimeout(resolve, milliseconds));

    function findAll(value, name, found = []) {
        if (value === null || typeof value !== "object") {
            return found;
        }
        for (const [key, child] of Object.entries(value)) {
            if (key === name) {
                found.push(child);
            } else {
                findAll(child, name, found);
            }
        }
        return found;
    }

    const findFirst = (value, name) => findAll(value, name)[0];

    // Right after Pear's start, the page can't send requests yet.
    async function request(path, body) {
        const deadline = Date.now() + READY_TIMEOUT;
        while (Date.now() < deadline) {
            const manager = document.querySelector("ytmusic-app")?.networkManager;
            if (manager !== undefined) {
                return manager.fetch(path, body);
            }
            await sleep(READY_INTERVAL);
        }
        throw new Error("YouTube Music isn't ready");
    }

    function largestThumbnail(renderer) {
        return findFirst(renderer, "thumbnails")?.at(-1)?.url ?? null;
    }

    // Of the first artist: the runs also link to the album.
    function artistIdOf(text) {
        const ids = (text?.runs ?? []).map((run) => run.navigationEndpoint?.browseEndpoint?.browseId);
        return ids.find((id) => id?.startsWith(CHANNEL_PREFIX)) ?? null;
    }

    function columnText(columns, index, name) {
        return textOf(columns?.[index]?.[name]?.text);
    }

    // Without an id, the title isn't available.
    function trackOf(renderer) {
        const play = findFirst(renderer.overlay, "watchEndpoint");
        const id = renderer.playlistItemData?.videoId ?? play?.videoId;
        if (!id) {
            return null;
        }
        const column = "musicResponsiveListItemFlexColumnRenderer";
        const details = renderer.flexColumns?.[1]?.[column]?.text;
        return {
            id,
            title: columnText(renderer.flexColumns, 0, column),
            // The album or the number of plays may follow.
            artist: textOf(details).split(SEPARATOR)[0],
            artist_id: artistIdOf(details),
            duration: columnText(renderer.fixedColumns, 0, "musicResponsiveListItemFixedColumnRenderer"),
            thumbnail: largestThumbnail(renderer.thumbnail),
        };
    }

    // The button for a new playlist has nothing to show or play. Albums are
    // playlists, too.
    function cardOf(renderer) {
        const card = {
            title: textOf(renderer.title),
            subtitle: textOf(renderer.subtitle),
            thumbnail: largestThumbnail(renderer.thumbnailRenderer),
        };
        const videoId = renderer.navigationEndpoint?.watchEndpoint?.videoId;
        if (videoId) {
            return { ...card, kind: "song", id: videoId, can_browse: false };
        }
        const browseId = renderer.navigationEndpoint?.browseEndpoint?.browseId ?? "";
        if (browseId.startsWith(PLAYLIST_PREFIX)) {
            const id = browseId.slice(PLAYLIST_PREFIX.length);
            return { ...card, kind: "playlist", id, can_browse: true };
        }
        if (browseId.startsWith(CHANNEL_PREFIX)) {
            return { ...card, kind: "artist", id: browseId, can_browse: true };
        }
        const playlistId = findFirst(renderer.thumbnailOverlay, "playlistId");
        if (playlistId) {
            const canBrowse = playlistId.startsWith(ALBUM_PREFIX);
            return { ...card, kind: "playlist", id: playlistId, can_browse: canBrowse };
        }
        return null;
    }

    const tracksOf = (value) =>
        findAll(value, "musicResponsiveListItemRenderer").map(trackOf).filter(Boolean);
    const cardsOf = (value) => findAll(value, "musicTwoRowItemRenderer").map(cardOf).filter(Boolean);

    // A carousel has its title in a header, the artist's songs have it directly.
    function shelfOf(shelf) {
        const title = shelf.title ?? findFirst(shelf.header, "title");
        return {
            title: textOf(title),
            tracks: tracksOf(shelf.contents),
            cards: cardsOf(shelf.contents),
        };
    }

    const nextToken = (list) => list?.continuations?.[0]?.nextContinuationData?.continuation;

    async function loadHome() {
        const shelves = [];
        let body = { browseId: HOME };
        for (let page = 0; page < MAX_HOME_PAGES && body !== null; page++) {
            const response = await request("/browse", body);
            const continued = response.continuationContents?.sectionListContinuation;
            const list = continued ?? findFirst(response.contents, "sectionListRenderer");
            const pageShelves = findAll(list?.contents, "musicCarouselShelfRenderer").map(shelfOf);
            shelves.push(...pageShelves.filter((shelf) => shelf.tracks.length + shelf.cards.length > 0));
            const continuation = nextToken(list);
            body = continuation ? { continuation } : null;
        }
        // Songs first: the quick picks. Their title depends on the language.
        const withSongs = shelves.filter((shelf) => shelf.tracks.length > 0);
        const others = shelves.filter((shelf) => shelf.tracks.length === 0);
        return { type: "home", shelves: [...withSongs, ...others] };
    }

    async function loadLibrary(order) {
        const playlists = [];
        let body = { browseId: LIBRARY_PLAYLISTS, ...order };
        for (let page = 0; page < MAX_PLAYLIST_PAGES && body !== null; page++) {
            const response = await request("/browse", body);
            const continued = response.continuationContents?.gridContinuation;
            const grid = continued ?? findFirst(response.contents, "gridRenderer");
            playlists.push(...cardsOf(grid?.items).filter((card) => card.can_browse));
            const continuation = nextToken(grid);
            body = continuation ? { continuation } : null;
        }
        return playlists;
    }

    // Only for sorting: the playlists are there without it, too.
    async function loadNewestIds() {
        try {
            const playlists = await loadLibrary({ params: RECENTLY_ADDED });
            return playlists.map((playlist) => playlist.id);
        } catch (error) {
            console.warn("music-player: no order by date", error);
            return [];
        }
    }

    async function loadPlaylists() {
        const [playlists, newest] = await Promise.all([loadLibrary({}), loadNewestIds()]);
        return { type: "playlists", playlists, newest };
    }

    async function loadPlaylist({ id }) {
        const response = await request("/browse", { browseId: PLAYLIST_PREFIX + id });
        // Not the suggestions below it, which are in another shelf
        let items = findFirst(response.contents, "musicPlaylistShelfRenderer")?.contents ?? [];
        const tracks = tracksOf(items);
        for (let page = 1; page < MAX_PLAYLIST_PAGES; page++) {
            const continuation = findFirst(items.at(-1), "continuationCommand")?.token;
            if (!continuation) {
                break;
            }
            const next = await request("/browse", { continuation });
            items = findFirst(next, "appendContinuationItemsAction")?.continuationItems ?? [];
            tracks.push(...tracksOf(items));
        }
        return { type: "playlist", id, tracks };
    }

    // Of a button in the header, e.g. the one for the mix
    function artistPlaylistOf(button) {
        const endpoint = button?.buttonRenderer?.navigationEndpoint;
        return endpoint?.watchEndpoint?.playlistId ?? endpoint?.watchPlaylistEndpoint?.playlistId ?? null;
    }

    async function loadArtist({ id }) {
        const response = await request("/browse", { browseId: id });
        const header = Object.values(response.header ?? {})[0];
        const list = findFirst(response.contents, "sectionListRenderer");
        const shelves = (list?.contents ?? [])
            .map((section) => section.musicShelfRenderer ?? section.musicCarouselShelfRenderer)
            .filter(Boolean)
            .map(shelfOf)
            .filter((shelf) => shelf.tracks.length + shelf.cards.length > 0);
        // The title of the top songs links to all of them.
        const songsId = findFirst(list?.contents?.[0]?.musicShelfRenderer?.title, "browseId");
        return {
            type: "artist",
            id,
            name: textOf(header?.title),
            thumbnail: largestThumbnail(header?.thumbnail),
            songs_id: songsId?.startsWith(PLAYLIST_PREFIX) ? songsId.slice(PLAYLIST_PREFIX.length) : null,
            radio_id: artistPlaylistOf(header?.startRadioButton),
            shelves,
        };
    }

    function choiceOf(option) {
        return {
            id: option.playlistId,
            title: textOf(option.title),
            contains_track: option.containsSelectedVideos === "ALL",
        };
    }

    // Only the playlists that can be changed
    async function loadPlaylistChoices({ id }) {
        const response = await request("/playlist/get_add_to_playlist", { videoIds: [id] });
        const choices = findAll(response, "playlistAddToOptionRenderer").map(choiceOf);
        return { type: "playlist_choices", id, choices };
    }

    // Without a dedupeOption, YouTube doesn't add a title twice.
    async function addToPlaylist({ id, playlist_id }) {
        const response = await request("/browse/edit_playlist", {
            playlistId: playlist_id,
            actions: [{ action: "ACTION_ADD_VIDEO", addedVideoId: id }],
        });
        if (response?.status !== "STATUS_SUCCEEDED") {
            throw new Error("YouTube Music didn't add the title, is it in the playlist already?");
        }
        return { type: "added_to_playlist", id, playlist_id };
    }

    // The commands, and what page.js reads the queue with
    const commands = Object.freeze({
        load_home: loadHome,
        load_playlists: loadPlaylists,
        load_playlist: loadPlaylist,
        load_artist: loadArtist,
        load_playlist_choices: loadPlaylistChoices,
        add_to_playlist: addToPlaylist,
    });
    return Object.freeze({ commands, artistIdOf });
})();
