// progress.js: reads what dot update says as it goes (progress, in lib.sh), for the update window and the
// icon. nothing here comes from gnome shell or gtk, so tests/gnome_state.js can run it

// the progress file's text as it stands; a last line still being written waits for its end
export function parse(text) {
    const result = {
        window: false, steps: [], number: 0, total: 0, current: '',
        warnings: [], todos: [], error: '', finished: false,
        apps: [], closing: '',
    };
    let planned = false;
    const now = () => result.steps.find(step => step.state === 'now');
    const end = () => {
        const step = now();
        if (step)
            step.state = step.ending ?? 'done';
    };

    for (const line of text.split('\n').slice(0, -1)) {
        const [word, ...rest] = line.split('\t');
        const value = rest.join('\t');
        switch (word) {
        case 'start':
            // again from the top, as the scripts an update has just pulled do
            Object.assign(result, {
                window: value === 'window', steps: [], warnings: [], todos: [], error: '', finished: false,
                apps: [], closing: '',
            });
            planned = false;
            break;
        case 'plan':
            result.steps.push({name: value, state: 'waiting'});
            planned = true;
            break;
        case 'step': {
            end();
            let step = result.steps.find(s => s.name === value && s.state === 'waiting');
            if (!step) {
                step = {name: value};
                result.steps.push(step);
            }
            step.state = 'now';
            break;
        }
        case 'skip':
            if (now())
                now().ending = 'skipped';
            break;
        case 'warn':
            result.warnings.push(value);
            if (now())
                now().ending = 'warned';
            break;
        case 'todo':
            if (!result.todos.includes(value))
                result.todos.push(value);
            break;
        case 'apps':
            // the open apps it asks about, and then the ones it waits for
            result.apps = value.split('|').filter(app => app);
            break;
        case 'closing':
            result.closing = value;
            break;
        case 'error':
            result.error = value;
            break;
        case 'finished':
            end();
            result.finished = true;
            break;
        }
    }

    const index = result.steps.findIndex(step => step.state === 'now');
    result.number = index + 1;
    result.total = planned ? result.steps.length : 0;
    result.current = result.steps[index]?.name ?? '';
    return result;
}

// a line as a terminal would leave it: no colours or cursor moves, and of a bar drawn over itself the last
export function clean(line) {
    return line
        // eslint-disable-next-line no-control-regex
        .replace(/\x1b\][^\x07\x1b]*(\x07|\x1b\\)/g, '')
        // eslint-disable-next-line no-control-regex
        .replace(/\x1b\[[0-9;?]*[ -/]*[@-~]/g, '')
        .replace(/\r+$/, '')
        .split('\r').pop()
        .trimEnd();
}

// how far dnf is, from one of its lines, "[ 5/38] mesa-...", or nothing
export function packageCount(line, installing) {
    const match = line.match(/^\[\s*(\d+)\/(\d+)\] (?!Total\b)/);
    return match ? `${installing ? 'Installing' : 'Downloading'} ${match[1]} of ${match[2]}` : '';
}
