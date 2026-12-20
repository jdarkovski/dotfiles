// tests/gnome_state.js: what the top bar's menu says for each state; tests/test_gnome.sh runs it with gjs
import System from 'system';

import * as State from '../fedora/home/gnome/.local/share/gnome-shell/extensions/dotfiles-updates@dotfiles/state.js';

import * as Modules from '../fedora/home/gnome/.local/share/gnome-shell/extensions/dotfiles-updates@dotfiles/modules.js';
import * as Progress from '../fedora/home/gnome/.local/share/gnome-shell/extensions/dotfiles-updates@dotfiles/progress.js';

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

// what an update has said so far
const lines = (...all) => all.map(l => `${l.replace('|', '\t')}\n`).join('');
const steps = p => p.steps.map(s => `${s.name}:${s.state}`).join(' ');
const begun = ['start|window', 'step|Dotfiles', 'plan|Snapshot', 'plan|Packages', 'plan|Apps'];

let p = Progress.parse('');
eq('nothing yet', '0 0  false', `${p.number} ${p.total} ${p.current} ${p.finished}`);
p = Progress.parse(lines('start|', 'step|Dotfiles'));
eq('no plan yet', '1 0 Dotfiles false', `${p.number} ${p.total} ${p.current} ${p.window}`);
p = Progress.parse(lines(...begun, 'step|Snapshot', 'skip|', 'step|Packages'));
eq('midway', 'Dotfiles:done Snapshot:skipped Packages:now Apps:waiting', steps(p));
eq('its count', '3 4 Packages true', `${p.number} ${p.total} ${p.current} ${p.window}`);
p = Progress.parse(lines(...begun, 'step|Snapshot', 'warn|no room', 'step|Packages', 'step|Apps', 'todo|restart', 'todo|restart', 'finished|'));
eq('the end, with a warning', 'Dotfiles:done Snapshot:warned Packages:done Apps:done', steps(p));
eq('what went wrong', 'true no room restart', `${p.finished} ${p.warnings} ${p.todos}`);
p = Progress.parse(lines(...begun, 'step|Snapshot', 'error|no good'));
eq('an error', 'no good false Snapshot', `${p.error} ${p.finished} ${p.current}`);
p = Progress.parse(lines('start|', 'step|Dotfiles', 'warn|old', ...begun));
eq('started again', 'Dotfiles:now Snapshot:waiting Packages:waiting Apps:waiting 0', `${steps(p)} ${p.warnings.length}`);
p = Progress.parse(lines('start|', 'step|Dotfiles', 'closing|Blender'));
eq('waits for an app', 'Blender', p.closing);
p = Progress.parse('start\twindow\nstep\tDotfiles\napps\tSteam|LM Studio\nclosing\tSteam\nclosing\t\n');
eq('open apps', 'Steam,LM Studio', p.apps.join());
eq('closed', '', p.closing);
eq('a line half written', 'Dotfiles', Progress.parse('start\t\nstep\tDotfiles\nste').current);
eq('a name half written', 'Dotfiles', Progress.parse('start\t\nstep\tDotfiles\nstep\tFedo').current);

const E = '\x1b';
eq('colours', '==> pulling the dotfiles', Progress.clean(`${E}[1;34m==>${E}[0m pulling the dotfiles\r`));
eq('a bar drawn over itself', '[3/4] Installing which 100%',
    Progress.clean(`[3/4] Installing which   0%${E}]9;4;1;50${E}\\\r${E}[0J[3/4] Installing which 100%\r`));
eq('a window title', 'hi', Progress.clean(`${E}]0;title\x07hi`));
eq('cursor hidden', 'Running transaction', Progress.clean(`${E}[?25hRunning transaction\r`));
eq('downloading', 'Downloading 5 of 38', Progress.packageCount('[ 5/38] mesa-0:26.1 100% | 1 MiB', false));
eq('installing', 'Installing 12 of 40', Progress.packageCount('[12/40] Upgrading mesa 100%', true));
eq('the total line', '', Progress.packageCount('[38/38] Total  100% | 1 MiB', false));
eq('another line', '', Progress.packageCount('Repositories loaded.', false));

// the window of switches: what goes on and off together
const modules = [
    {id: 'look', name: 'Look', needs: [], on: true},
    {id: 'code', name: 'Code', needs: [], on: false},
    {id: 'games', name: 'Games', needs: ['code'], on: false},
    {id: 'claude', name: 'Claude', needs: ['code'], on: false},
];
const first = Modules.initial(modules);
eq('as they are', 'look false', `${[...first]} ${Modules.changed(modules, first)}`);
let turned = Modules.toggle(modules, first, 'games');
eq('on, with what it needs', 'look,games,code|Games needs Code, so it’s on too', `${[...turned.next]}|${turned.also}`);
eq('a change', true, Modules.changed(modules, turned.next));
turned = Modules.toggle(modules, turned.next, 'claude');
eq('which is on already', '', turned.also);
turned = Modules.toggle(modules, turned.next, 'code');
eq('off, with the ones that need it', 'look|Games and Claude need Code, so they’re off too', `${[...turned.next]}|${turned.also}`);
eq('back where it was', false, Modules.changed(modules, turned.next));
eq('the first is as it was', 'look', [...first].join());

// parts: a module is on while any of its parts is
const part = (id, name, parent, needs = [], on = false) => ({id, name, parent, needs, on, what: `${name}.`});
const tree = [
    {...part('code', 'Code', null), what: 'All code'}, part('code/langs', 'Languages', 'code'), part('code/editor', 'Editor', 'code'),
    part('games', 'Games', null, ['code/langs']), part('games/a', 'A', 'games'), part('games/b', 'B', 'games'),
    part('look', 'Look', null, [], true),
];
const none = Modules.initial(tree);
turned = Modules.toggle(tree, none, 'games/a');
eq('a part, with its module and what that needs', 'look,games/a,games,code/langs,code|A needs Languages, so it’s on too', `${[...turned.next]}|${turned.also}`);
eq('a part is a change', true, Modules.changed(tree, turned.next));
eq('and off again', 'look,code/langs,code', [...Modules.toggle(tree, turned.next, 'games/a').next].join());
let all = Modules.toggle(tree, none, 'games');
eq('a module is all its parts', 'look,games,games/a,games/b,code/langs,code|Games needs Languages, so it’s on too', `${[...all.next]}|${all.also}`);
turned = Modules.toggle(tree, all.next, 'code/langs');
eq('the last part takes its module, and what needs it', 'look|Games needs Languages, so it’s off too', `${[...turned.next]}|${turned.also}`);
eq('a module off takes its parts', 'look,code/langs,code|', (t => `${[...t.next]}|${t.also}`)(Modules.toggle(tree, all.next, 'games')));
eq('a part off leaves the rest', 'code', [...Modules.toggle(tree, new Set(['code', 'code/langs', 'code/editor']), 'code/editor').next].filter(id => !id.includes('/')).join());

// what a change comes to, for the bar with apply in it
const words = ({added, removed}) => `${added}|${removed}`;
eq('nothing', '|', words(Modules.changes(tree, none)));
eq('a part on, with what it needs', 'Languages,A|', words(Modules.changes(tree, Modules.toggle(tree, none, 'games/a').next)));
eq('a whole module on', 'Languages,Games|', words(Modules.changes(tree, all.next)));
const here = tree.map(m => ({...m, on: all.next.has(m.id)}));
eq('a part off', '|B', words(Modules.changes(here, Modules.toggle(here, Modules.initial(here), 'games/b').next)));
eq('a module off', '|Games', words(Modules.changes(here, Modules.toggle(here, Modules.initial(here), 'games').next)));
eq('the last part is the module', '|Games', words(Modules.changes(tree.map(m => ({...m, on: ['games', 'games/a'].includes(m.id)})), new Set())));
// the first page: a row for each module with parts, and one for all the others
const pages = Modules.pages(tree);
eq('pages', 'code:code/langs,code/editor games:games/a,games/b extras:look', pages.map(page => `${page.id}:${page.items.map(item => item.id)}`).join(' '));
eq('the last is extras', 'Extras', pages.at(-1).name);

System.exit(failed ? 1 : 0);
