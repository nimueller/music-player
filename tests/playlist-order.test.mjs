import assert from "node:assert/strict";
import test from "node:test";

import { ALPHABETICAL, CUSTOM, NEWEST, arrange, move, toggle } from "../ui/playlist-order.mjs";

const playlists = [
    { id: "1", title: "rock" },
    { id: "2", title: "Evening" },
    { id: "3", title: "Pop" },
];

function arrangedIds(sort, { custom = [], newest = [], pinned = [] } = {}) {
    const arranged = arrange(playlists, sort, custom, newest, pinned);
    return arranged.map(playlist => playlist.id);
}

test("sorts by title, regardless of the case", () => {
    assert.deepEqual(arrangedIds(ALPHABETICAL), ["2", "3", "1"]);
});

test("sorts by the newest, or by title without that order", () => {
    assert.deepEqual(arrangedIds(NEWEST, { newest: ["3", "1", "2"] }), ["3", "1", "2"]);
    assert.deepEqual(arrangedIds(NEWEST), ["2", "3", "1"]);
});

test("puts new playlists first in the custom order", () => {
    assert.deepEqual(arrangedIds(CUSTOM, { custom: ["3", "1"] }), ["2", "3", "1"]);
});

test("keeps the order among the pinned playlists", () => {
    assert.deepEqual(arrangedIds(ALPHABETICAL, { pinned: ["1", "3"] }), ["3", "1", "2"]);
});

test("doesn't change the playlists themselves", () => {
    arrangedIds(ALPHABETICAL);
    assert.deepEqual(playlists.map(playlist => playlist.id), ["1", "2", "3"]);
});

test("moves up, down and not onto itself", () => {
    assert.deepEqual(move(["1", "2", "3"], "3", "1", false), ["3", "1", "2"]);
    assert.deepEqual(move(["1", "2", "3"], "1", "3", true), ["2", "3", "1"]);
    assert.deepEqual(move(["1", "2", "3"], "2", "2", true), ["1", "2", "3"]);
});

test("pins and unpins", () => {
    assert.deepEqual(toggle(["1"], "2"), ["1", "2"]);
    assert.deepEqual(toggle(["1", "2"], "1"), ["2"]);
});
