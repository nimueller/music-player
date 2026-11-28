import assert from "node:assert/strict";
import test from "node:test";

import { loadedSize, scaledUrl } from "../ui/cover-source.mjs";

test("loads the next larger size, up to the largest", () => {
    assert.equal(loadedSize(48), 64);
    assert.equal(loadedSize(96), 96);
    assert.equal(loadedSize(320), 384);
    assert.equal(loadedSize(2000), 544);
});

test("scales square pictures of Google's servers", () => {
    const url = "https://lh3.googleusercontent.com/abc=w544-h544-l90-rj";
    assert.equal(scaledUrl(url, 96), "https://lh3.googleusercontent.com/abc=w96-h96-l90-rj");
    const other = "https://yt3.ggpht.com/a/b=w226-h226";
    assert.equal(scaledUrl(other, 128), "https://yt3.ggpht.com/a/b=w128-h128");
});

test("leaves other pictures as they are", () => {
    for (const url of [
        "",
        "https://i.ytimg.com/vi/abc/hqdefault.jpg?sqp=x",
        "https://lh3.googleusercontent.com/abc=w400-h225-l90-rj",
        "https://example.com/abc=w544-h544",
    ]) {
        assert.equal(scaledUrl(url, 96), url);
    }
});
