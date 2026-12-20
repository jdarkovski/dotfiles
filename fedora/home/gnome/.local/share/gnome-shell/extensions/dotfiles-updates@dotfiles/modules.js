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

// what a module has, or the names of its parts that are on where that's only some of them
export function summary(modules, on, id) {
    const all = parts(modules, id);
    const some = all.filter(part => on.has(part.id));
    return some.length && some.length < all.length
        ? `Only ${sentence(some.map(part => part.name))}`
        : modules.find(module => module.id === id).what;
}

// what else a change turned over, by name: a module stands for its parts where all of them came, or where it went, and
// otherwise its parts are named
function others(modules, id, changed, went) {
    const own = modules.find(module => module.id === id).parent;
    const also = modules.filter(m => changed.includes(m.id) && m.id !== id && m.id !== own && m.parent !== id);
    const whole = m => went || parts(modules, m.id).every(part => also.includes(part));
    return also.filter(m => m.parent ? !also.some(other => other.id === m.parent && whole(other)) : whole(m)).map(m => m.label);
}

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
