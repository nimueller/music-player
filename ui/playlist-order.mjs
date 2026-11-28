// The order of the playlists in the sidebar. Without QML, so that Node can
// test it (tests/playlist-order.test.mjs).

export const ALPHABETICAL = "alphabetical";
export const NEWEST = "newest";
export const CUSTOM = "custom";

function compareTitles(first, second) {
    return first.title.toLowerCase().localeCompare(second.title.toLowerCase());
}

// Playlists that aren't in the list of ids come first: they are new.
function compareByIds(ids) {
    return (first, second) => ids.indexOf(first.id) - ids.indexOf(second.id);
}

function comparison(sort, customIds, newestIds) {
    if (sort === CUSTOM) {
        return compareByIds(customIds);
    }
    if (sort === NEWEST && newestIds.length > 0) {
        return compareByIds(newestIds);
    }
    return compareTitles;
}

// The pinned playlists come first, in the same order as the others.
export function arrange(playlists, sort, customIds, newestIds, pinnedIds) {
    const sorted = [...playlists].sort(comparison(sort, customIds, newestIds));
    const pinned = sorted.filter(playlist => pinnedIds.includes(playlist.id));
    const others = sorted.filter(playlist => !pinnedIds.includes(playlist.id));
    return [...pinned, ...others];
}

// The ids with one of them moved before or after another.
export function move(ids, movedId, targetId, isAfter) {
    if (movedId === targetId) {
        return [...ids];
    }
    const result = ids.filter(id => id !== movedId);
    const target = result.indexOf(targetId);
    result.splice(isAfter ? target + 1 : target, 0, movedId);
    return result;
}

export function toggle(ids, id) {
    if (ids.includes(id)) {
        return ids.filter(other => other !== id);
    }
    return [...ids, id];
}
