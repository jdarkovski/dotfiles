// state.js: what the menu says for a state, the file dotfiles-updates writes. nothing here comes from
// gnome shell, so tests/gnome_state.js can run it

const MINUTE = 60;
const HOUR = 60 * MINUTE;
const DAY = 24 * HOUR;

export const SOURCES = ['dotfiles', 'packages', 'flatpaks'];

const count = (n, one) => `${n} ${one}${n === 1 ? '' : 's'}`;

// the state in a file's text, or null when it holds none
export function parse(text) {
    try {
        const state = JSON.parse(text);
        return state && typeof state === 'object' && !Array.isArray(state) ? state : null;
    } catch {
        return null;
    }
}

// how many updates wait, as far as is known
export function total(state) {
    return SOURCES.reduce((sum, name) => sum + (state?.[name]?.items.length ?? 0), 0);
}

export function titleText(state) {
    return state?.version ? `Dotfiles ${state.version}` : 'Dotfiles';
}

// a check that failed never reads as up to date: it keeps what the last good one found
export function rowText(source) {
    if (!source)
        return 'not checked yet';
    if (source.items.length)
        return count(source.items.length, 'update');
    return source.ok ? 'up to date' : "couldn't check";
}

// when everything shown was last known to be so: the oldest of the three
export function checkedText(state, now) {
    if (!state?.attempted)
        return 'never checked';
    const times = SOURCES.map(name => state[name]?.checked);
    if (!times.every(Boolean))
        return 'last check incomplete';
    const ago = now - Math.min(...times);
    if (ago < MINUTE)
        return 'checked just now';
    if (ago < HOUR)
        return `checked ${Math.floor(ago / MINUTE)} min ago`;
    if (ago < DAY)
        return `checked ${Math.floor(ago / HOUR)} h ago`;
    return `checked ${count(Math.floor(ago / DAY), 'day')} ago`;
}

// a check every four hours, or half an hour after one that failed
export function isDue(state, now) {
    if (!state?.attempted || state.attempted > now)
        return true;
    const wait = SOURCES.every(name => state[name]?.ok) ? 4 * HOUR : HOUR / 2;
    return now - state.attempted >= wait;
}
