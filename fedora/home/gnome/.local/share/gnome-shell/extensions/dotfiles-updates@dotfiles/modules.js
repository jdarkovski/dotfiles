// modules.js: which modules go on and off together, for the window of switches. nothing here comes from gtk, so
// tests/gnome_state.js can run it. the modules are what dot modules json prints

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

// the set with that module turned over, and what else that turned over, in words, or nothing
export function toggle(modules, on, id) {
    const next = new Set(on);
    const module = modules.find(m => m.id === id);
    const also = [];
    if (on.has(id)) {
        const off = [id];
        for (const gone of off) {
            next.delete(gone);
            off.push(...modules.filter(m => next.has(m.id) && m.needs.includes(gone) && !off.includes(m.id)).map(m => m.id));
        }
        also.push(...modules.filter(m => m.id !== id && off.includes(m.id)).map(m => m.name));
        return {
            next,
            also: also.length
                ? `${sentence(also)} ${also.length === 1 ? 'needs' : 'need'} ${module.name}, so ${also.length === 1 ? 'it’s' : 'they’re'} off too`
                : '',
        };
    }
    const wanted = [id];
    for (const want of wanted) {
        next.add(want);
        wanted.push(...modules.find(m => m.id === want).needs.filter(need => !next.has(need) && !wanted.includes(need)));
    }
    also.push(...modules.filter(m => m.id !== id && wanted.includes(m.id)).map(m => m.name));
    return {
        next,
        also: also.length ? `${module.name} needs ${sentence(also)}, so ${also.length === 1 ? 'it’s' : 'they’re'} on too` : '',
    };
}
