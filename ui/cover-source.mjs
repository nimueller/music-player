// Which size of a cover to load. Without QML, so that Node can test it
// (tests/cover-source.test.mjs).

// Few sizes, so that resizing the window rarely loads the covers again
const SIZES = [64, 96, 128, 192, 256, 384, 544];
// Google's servers scale square pictures to the size at the end of the URL.
// Others, e.g. those of videos, are wider, and would be cut differently.
const SCALABLE = /^(https:\/\/[^/]+\.(?:googleusercontent|ggpht)\.com\/.*=)w(\d+)-h(\d+)/;

export function loadedSize(pixels) {
    return SIZES.find(size => size >= pixels) ?? SIZES[SIZES.length - 1];
}

export function scaledUrl(url, size) {
    const match = SCALABLE.exec(url);
    if (match === null || match[2] !== match[3]) {
        return url;
    }
    const rest = url.slice(match[0].length);
    return `${match[1]}w${size}-h${size}${rest}`;
}
