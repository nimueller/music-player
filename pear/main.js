// Loaded into Pear Desktop's main process (electron -r): lets the daemon
// control the page over a Unix socket, one JSON object per line. Pear's own
// API server isn't used: every website may talk to it, and adding a title
// with it takes seconds.
//
// The page is signed in, so only the commands below are passed on to it, and
// their arguments only as data.

const { app, BrowserWindow } = require("electron");
const fs = require("node:fs");
const net = require("node:net");
const path = require("node:path");

const PAGE_ORIGIN = "https://music.youtube.com";
const PAGE_SCRIPT = ["content.js", "page.js"]
    .map((name) => fs.readFileSync(path.join(__dirname, name), "utf8"))
    .join("\n");
const POLL_INTERVAL = 250;
// While the page is loading, scripts in it may never answer.
const POLL_TIMEOUT = 10000;
// A long playlist takes several requests.
const COMMAND_TIMEOUT = 30000;
const MAX_LINE_LENGTH = 10000;
const ONLY_OWNER = 0o700;

const VIDEO_ID = /^[A-Za-z0-9_-]{11}$/;
const PLAYLIST_ID = /^[A-Za-z0-9_-]{2,100}$/;
const LIKE_STATUSES = ["LIKE", "DISLIKE", "INDIFFERENT"];

const isVideoId = (value) => typeof value === "string" && VIDEO_ID.test(value);
const isPlaylistId = (value) => typeof value === "string" && PLAYLIST_ID.test(value);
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
    load_home: () => true,
    load_playlists: () => true,
    load_playlist: ({ id }) => isPlaylistId(id),
    load_playlist_choices: ({ id }) => isVideoId(id),
    add_to_playlist: ({ id, playlist_id }) => isVideoId(id) && isPlaylistId(playlist_id),
};

const clients = new Set();
let lastState = "";
let lastPosition = -1;
let pollTimer = null;
let isPolling = false;

function findPage() {
    const pages = BrowserWindow.getAllWindows().map((window) => window.webContents);
    return pages.find((page) => URL.parse(page.getURL())?.origin === PAGE_ORIGIN);
}

async function runInPage(call, timeLimit) {
    const page = findPage();
    if (page === undefined) {
        throw new Error("YouTube Music isn't open in Pear");
    }
    let timer;
    const timeout = new Promise((_, reject) => {
        timer = setTimeout(() => reject(new Error("the page doesn't answer")), timeLimit);
    });
    const result = page.executeJavaScript(`${PAGE_SCRIPT}\n${call}`, true);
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
    if (serialized !== lastState) {
        lastState = serialized;
        broadcast({ type: "state", ...state });
    }
    if (position !== lastPosition) {
        lastPosition = position;
        broadcast({ type: "position", seconds: position });
    }
}

async function poll() {
    if (isPolling) {
        return;
    }
    isPolling = true;
    clearTimeout(pollTimer);
    try {
        publish(await runInPage("musicPlayer.snapshot()", POLL_TIMEOUT));
    } catch {
        // The page is loading or was closed: the next poll tries again.
    } finally {
        isPolling = false;
    }
    if (clients.size > 0) {
        pollTimer = setTimeout(poll, POLL_INTERVAL);
    }
}

async function handleLine(client, line) {
    try {
        const request = JSON.parse(line);
        const isKnown = Object.hasOwn(COMMANDS, request?.command);
        if (!isKnown || !COMMANDS[request.command](request)) {
            throw new Error("invalid command");
        }
        const call = `musicPlayer.run(${JSON.stringify(request)})`;
        const answer = await runInPage(call, COMMAND_TIMEOUT);
        if (answer !== null) {
            send(client, answer);
        }
        await poll();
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
    poll();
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
