// Loaded into Pear Desktop's main process (electron -r): lets the daemon
// control the page over a Unix socket, one JSON object per line. Pear's own
// API server isn't used: every website may talk to it, and adding a title
// with it takes seconds.
//
// The page is signed in, so only the commands below are passed on to it, and
// their arguments only as data.

const { app, BrowserWindow, net: electronNet } = require("electron");
const { spawnSync } = require("node:child_process");
const fs = require("node:fs");
const net = require("node:net");
const path = require("node:path");

const PAGE_ORIGIN = "https://music.youtube.com";
const PAGE_SCRIPT = ["content.js", "page.js"]
    .map((name) => fs.readFileSync(path.join(__dirname, name), "utf8"))
    .join("\n");
// Changes often come in groups.
const BATCH_DELAY = 50;
const RETRY_DELAY = 1000;
// While the page is loading, scripts in it may never answer. Otherwise it
// answers earlier than this, also without a change (HEARTBEAT in page.js).
const WATCH_TIMEOUT = 15000;
// Until the desktop has noticed that a closed window is gone
const REOPEN_DELAY = 200;
// Pear shows this page instead of YouTube Music when loading it failed, e.g.
// when Pear starts before the internet connection is up. It doesn't try
// again by itself, so the script loads YouTube Music again this often.
const ERROR_PAGE_PATH = "/assets/error.html";
const RELOAD_DELAY = 5000;
// Closes all windows at the end of a Hyprland session and waits for their
// programs
const SHUTDOWN_PROGRAM = "hyprshutdown";
// A long playlist takes several requests.
const COMMAND_TIMEOUT = 30000;
const MAX_LINE_LENGTH = 10000;
const ONLY_OWNER = 0o700;

const VIDEO_ID = /^[A-Za-z0-9_-]{11}$/;
const PLAYLIST_ID = /^[A-Za-z0-9_-]{2,100}$/;
const ARTIST_ID = /^UC[A-Za-z0-9_-]{22}$/;
const LIKE_STATUSES = ["LIKE", "DISLIKE", "INDIFFERENT"];

const isVideoId = (value) => typeof value === "string" && VIDEO_ID.test(value);
const isPlaylistId = (value) => typeof value === "string" && PLAYLIST_ID.test(value);
const isArtistId = (value) => typeof value === "string" && ARTIST_ID.test(value);
const isIndex = (value) => Number.isInteger(value) && value >= 0;
const isPercent = (value) => Number.isFinite(value) && value >= 0 && value <= 100;

// Each command with the check of its arguments
const COMMANDS = {
    open: ({ id, playlist_id }) =>
        isVideoId(id) && (playlist_id === null || isPlaylistId(playlist_id)),
    open_playlist: ({ id }) => isPlaylistId(id),
    enqueue: ({ id, play_next }) => isVideoId(id) && typeof play_next === "boolean",
    jump: ({ index }) => isIndex(index),
    remove: ({ index }) => isIndex(index),
    move: ({ from, to }) => isIndex(from) && isIndex(to),
    toggle_pause: () => true,
    next: () => true,
    previous: () => true,
    seek: ({ seconds }) => Number.isFinite(seconds) && seconds >= 0,
    set_volume: ({ percent }) => isPercent(percent),
    set_like: ({ status }) => LIKE_STATUSES.includes(status),
    switch_repeat: () => true,
    shuffle: () => true,
    show_window: () => true,
    load_home: () => true,
    load_playlists: () => true,
    load_playlist: ({ id }) => isPlaylistId(id),
    load_artist: ({ id }) => isArtistId(id),
    load_playlist_choices: ({ id }) => isVideoId(id),
    add_to_playlist: ({ id, playlist_id }) => isVideoId(id) && isPlaylistId(playlist_id),
};

const clients = new Set();
let lastState = "";
let lastPosition = -1;
let currentWatch = 0;

let mainWindow = null;
let isQuitting = false;
// The next attempt to load YouTube Music, per page: only one, also when the
// error page loads again in the meantime
const reloadTimers = new WeakMap();

const sleep = (milliseconds) => new Promise((resolve) => setTimeout(resolve, milliseconds));

function findPage() {
    const pages = BrowserWindow.getAllWindows().map((window) => window.webContents);
    return pages.find((page) => URL.parse(page.getURL())?.origin === PAGE_ORIGIN);
}

async function runInPage(code, timeLimit) {
    const page = findPage();
    if (page === undefined) {
        throw new Error("YouTube Music isn't open in Pear");
    }
    let timer;
    const timeout = new Promise((_, reject) => {
        timer = setTimeout(() => reject(new Error("the page doesn't answer")), timeLimit);
    });
    const result = page.executeJavaScript(code, true);
    try {
        return await Promise.race([result, timeout]);
    } finally {
        clearTimeout(timer);
    }
}

function send(client, message) {
    client.write(`${JSON.stringify(message)}\n`);
}

function broadcast(message) {
    for (const client of clients) {
        send(client, message);
    }
}

function publish({ state, position }) {
    const serialized = JSON.stringify(state);
    // Without a state, only the position has changed.
    if (state !== null && serialized !== lastState) {
        lastState = serialized;
        broadcast({ type: "state", ...state });
    }
    if (position !== lastPosition) {
        lastPosition = position;
        broadcast({ type: "position", seconds: position });
    }
}

// The page answers when something has changed. A newer watch, e.g. of a newly
// loaded page, replaces an older one, whose page may never answer.
async function watch() {
    const watchNumber = ++currentWatch;
    const isCurrent = () => watchNumber === currentWatch && clients.size > 0;
    let isInstalled = false;
    while (isCurrent()) {
        try {
            const change = isInstalled
                ? await runInPage("musicPlayer.nextChange()", WATCH_TIMEOUT)
                : await runInPage(`${PAGE_SCRIPT}\nmusicPlayer.snapshot()`, COMMAND_TIMEOUT);
            isInstalled = true;
            if (isCurrent()) {
                publish(change);
            }
            await sleep(BATCH_DELAY);
        } catch {
            // The page is loading or was closed: try again.
            isInstalled = false;
            await sleep(RETRY_DELAY);
        }
    }
}

function isErrorPage(contents) {
    const url = URL.parse(contents.getURL());
    return url?.protocol === "file:" && url.pathname.endsWith(ERROR_PAGE_PATH);
}

// The error page's "Retry" button doesn't help here: it only reloads the
// focused window, and Pear's window stays on a hidden workspace. If loading
// fails again, Pear shows the error page again, and its dom-ready schedules
// the next attempt.
function reloadLater(contents) {
    clearTimeout(reloadTimers.get(contents));
    const timer = setTimeout(() => {
        reloadTimers.delete(contents);
        if (contents.isDestroyed() || !isErrorPage(contents)) {
            return;
        }
        if (!electronNet.isOnline()) {
            reloadLater(contents);
            return;
        }
        // A failure shows the error page again, so it needs no handling here.
        contents.loadURL(PAGE_ORIGIN).catch(() => {});
    }, RELOAD_DELAY);
    reloadTimers.set(contents, timer);
}

function showWindow() {
    if (mainWindow === null) {
        throw new Error("Pear has no window");
    }
    mainWindow.show();
    mainWindow.focus();
}

function isSessionEnding() {
    const user = String(process.getuid());
    return spawnSync("pgrep", ["-x", "-u", user, SHUTDOWN_PROGRAM]).status === 0;
}

// Pear would quit with its window, and the music would stop. The window isn't
// kept hidden: YouTube Music sometimes stopped playing in a hidden one. Opening
// it again without the focus lets the desktop's rules put it out of sight.
function keepOpen(window) {
    window.on("close", (event) => {
        if (isQuitting || isSessionEnding()) {
            return;
        }
        event.preventDefault();
        window.hide();
        setTimeout(() => {
            if (!window.isDestroyed()) {
                window.showInactive();
            }
        }, REOPEN_DELAY);
    });
    window.on("closed", () => {
        mainWindow = null;
    });
}

async function handleLine(client, line) {
    try {
        const request = JSON.parse(line);
        const isKnown = Object.hasOwn(COMMANDS, request?.command);
        if (!isKnown || !COMMANDS[request.command](request)) {
            throw new Error("invalid command");
        }
        if (request.command === "show_window") {
            showWindow();
            return;
        }
        const call = `musicPlayer.run(${JSON.stringify(request)})`;
        const answer = await runInPage(`${PAGE_SCRIPT}\n${call}`, COMMAND_TIMEOUT);
        if (answer !== null) {
            send(client, answer);
        }
    } catch (error) {
        // The page also rejects requests with something else than an Error.
        const message = error?.message || "YouTube Music refused the request";
        send(client, { type: "error", message });
    }
}

function accept(client) {
    let buffer = "";
    clients.add(client);
    // A new client needs the whole state.
    lastState = "";
    lastPosition = -1;
    client.setEncoding("utf8");
    client.on("data", (data) => {
        const lines = (buffer + data).split("\n");
        buffer = lines.pop();
        if (buffer.length > MAX_LINE_LENGTH) {
            client.destroy();
            return;
        }
        for (const line of lines) {
            handleLine(client, line);
        }
    });
    client.on("close", () => clients.delete(client));
    // "close" follows and removes the client.
    client.on("error", () => {});
    watch();
}

function listen(socket) {
    fs.rmSync(socket, { force: true });
    const server = net.createServer(accept);
    server.on("error", (error) => console.error("music-player:", error.message));
    server.listen(socket);
}

// Starting Pear a second time only shows the first one's window: that process
// must not take the socket away.
function listenIfUnused(socket) {
    const probe = net.connect(socket);
    probe.on("connect", () => probe.destroy());
    probe.on("error", () => listen(socket));
}

app.on("before-quit", () => {
    isQuitting = true;
});

// Pear's first window is its main one. Others, e.g. for signing in to another
// service, close as usual.
app.on("browser-window-created", (_event, window) => {
    if (mainWindow === null) {
        mainWindow = window;
        keepOpen(window);
    }
});

// A newly loaded page doesn't have the script yet.
app.on("web-contents-created", (_event, contents) => {
    contents.on("dom-ready", () => {
        if (contents === findPage()) {
            watch();
        } else if (isErrorPage(contents)) {
            reloadLater(contents);
        }
    });
});

app.whenReady().then(() => {
    const runtime = process.env.XDG_RUNTIME_DIR;
    if (!runtime) {
        console.error("music-player: XDG_RUNTIME_DIR isn't set");
        return;
    }
    const directory = path.join(runtime, "music-player");
    fs.mkdirSync(directory, { recursive: true, mode: ONLY_OWNER });
    fs.chmodSync(directory, ONLY_OWNER);
    listenIfUnused(path.join(directory, "pear.sock"));
});
