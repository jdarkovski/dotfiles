// modules.js: which modules go on and off together, for the window of switches. nothing here comes from gtk, so
// tests/gnome_state.js can run it. the modules are what dot modules json prints: each with its parts after it, which
// name it as their parent. it's on while any of them is

export const initial = modules => new Set(modules.filter(module => module.on).map(module => module.id));

// whether there's anything to apply: a switch turned over, or a change before this one that didn't finish
export function changed(modules, on) {
    return unfinished(modules) || modules.some(module => module.on !== on.has(module.id));
}

export const unfinished = modules => modules.some(module => module.unfinished);

// "a", "a and b", "a, b and c"
export function sentence(names) {
    return names.length < 2 ? names.join('') : `${names.slice(0, -1).join(', ')} and ${names.at(-1)}`;
}

export const parts = (modules, id) => modules.filter(module => module.parent === id);

// the first page's rows, each a page of its own: every module with parts, and extras, which has all the others
export function pages(modules) {
    const tops = modules.filter(module => !module.parent);
    return [
        ...tops.filter(top => parts(modules, top.id).length).map(top => ({id: top.id, name: top.name, items: parts(modules, top.id)})),
        {id: 'extras', name: 'Extras', items: tops.filter(top => !parts(modules, top.id).length)},
    ];
}

// the names of those that changed: a module stands for its parts where all of them came, or where it went, and
// otherwise its parts are named
function said(modules, ids, went) {
    const whole = id => went || parts(modules, id).every(part => ids.includes(part.id));
    return modules.filter(m => ids.includes(m.id) &&
        (m.parent ? !(ids.includes(m.parent) && whole(m.parent)) : whole(m.id))).map(m => m.name);
}

// what a module or part turned over beside itself, its own module and its own parts
function others(modules, id, changed, went) {
    const own = modules.find(module => module.id === id).parent;
    return said(modules, modules.filter(m => changed.includes(m.id) && m.id !== id && m.id !== own && m.parent !== id).map(m => m.id), went);
}

// what would be turned on and off, by name
export const changes = (modules, on) => ({
    added: said(modules, modules.filter(m => on.has(m.id) && !m.on).map(m => m.id), false),
    removed: said(modules, modules.filter(m => !on.has(m.id) && m.on).map(m => m.id), true),
});

// the set with that module or part turned over, and what else that turned over, in words, or nothing
export function toggle(modules, on, id) {
    const next = new Set(on);
    const {name} = modules.find(m => m.id === id);
    if (on.has(id)) {
        const off = [id];
        for (const gone of off) {
            next.delete(gone);
            off.push(...modules.filter(m => next.has(m.id) && !off.includes(m.id) && (m.needs.includes(gone) || m.parent === gone ||
                (parts(modules, m.id).some(part => part.id === gone) && !parts(modules, m.id).some(part => next.has(part.id))))).map(m => m.id));
        }
        const also = others(modules, id, off, true);
        return {
            next,
            also: also.length
                ? `${sentence(also)} ${also.length === 1 ? 'needs' : 'need'} ${name}, so ${also.length === 1 ? 'it’s' : 'they’re'} off too`
                : '',
        };
    }
    const wanted = [id, ...parts(modules, id).map(part => part.id)];
    for (const want of wanted) {
        next.add(want);
        const {needs, parent} = modules.find(m => m.id === want);
        wanted.push(...[...needs, ...parent ? [parent] : []].filter(need => !next.has(need) && !wanted.includes(need)));
    }
    const also = others(modules, id, wanted.filter(want => !on.has(want)), false);
    return {
        next,
        also: also.length ? `${name} needs ${sentence(also)}, so ${also.length === 1 ? 'it’s' : 'they’re'} on too` : '',
    };
}
