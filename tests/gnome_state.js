// tests/gnome_state.js: what the top bar's menu says for each state; tests/test_gnome.sh runs it with gjs
import System from 'system';

import * as State from '../fedora/home/gnome/.local/share/gnome-shell/extensions/dotfiles-updates@dotfiles/state.js';

let failed = false;
function eq(label, wanted, got) {
    if (wanted === got)
        return;
    printerr(`FAIL: ${label}: wanted [${wanted}], got [${got}]`);
    failed = true;
}

const now = 1_000_000;
const HOUR = 3600;
const source = (count, {ok = true, ago = 0} = {}) =>
    ({ok, checked: ago === null ? null : now - ago, items: Array(count).fill('x')});
const state = (over = {}) => ({
    version: '1.2.0', changelog: 'file:///x', attempted: now,
    dotfiles: source(0), packages: source(25), flatpaks: source(3), ...over,
});

eq('a file cut short', null, State.parse('{"version": "1'));
eq('not a state', null, State.parse('[]'));
eq('empty', null, State.parse(''));
eq('a state', '1.2.0', State.parse(JSON.stringify(state())).version);

eq('total', 28, State.total(state()));
eq('total with nothing known', 0, State.total(null));
eq('total with a part missing', 25, State.total({packages: source(25)}));

eq('title', 'Dotfiles 1.2.0', State.titleText(state()));
eq('title, no release', 'Dotfiles', State.titleText(state({version: ''})));
eq('title, unknown', 'Dotfiles', State.titleText(null));

eq('none', 'up to date', State.rowText(source(0)));
eq('one', '1 update', State.rowText(source(1)));
eq('many', '25 updates', State.rowText(source(25)));
eq('failed, with older items', '25 updates', State.rowText(source(25, {ok: false})));
eq('failed, with none', "couldn't check", State.rowText(source(0, {ok: false})));
eq('never checked', 'not checked yet', State.rowText(undefined));

const ago = seconds => State.checkedText(state({packages: source(1, {ago: seconds})}), now);
eq('just now', 'checked just now', ago(59));
eq('minutes', 'checked 5 min ago', ago(5 * 60 + 10));
eq('hours', 'checked 3 h ago', ago(3 * HOUR + 10));
eq('a day', 'checked 1 day ago', ago(30 * HOUR));
eq('days', 'checked 3 days ago', ago(73 * HOUR));
eq('a clock set back', 'checked just now', ago(-500));
eq('one part never checked', 'last check incomplete', State.checkedText(state({packages: source(0, {ok: false, ago: null})}), now));
eq('no state', 'never checked', State.checkedText(null, now));

eq('due with no state', true, State.isDue(null, now));
eq('not due', false, State.isDue(state({attempted: now - 3 * HOUR}), now));
eq('due after four hours', true, State.isDue(state({attempted: now - 4 * HOUR}), now));
const broken = source(1, {ok: false});
eq('a failure waits', false, State.isDue(state({attempted: now - 29 * 60, dotfiles: broken}), now));
eq('then tries sooner', true, State.isDue(state({attempted: now - 30 * 60, dotfiles: broken}), now));
eq('due when the clock went back', true, State.isDue(state({attempted: now + HOUR}), now));

System.exit(failed ? 1 : 0);
