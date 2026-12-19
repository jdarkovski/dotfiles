// updater.js: the update window. it runs dot update in a hidden terminal, shows the progress dot update
// writes, and hands sudo the password. closed, it carries on out of sight until the update ends

import Adw from 'gi://Adw?version=1';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import Gio from 'gi://Gio';
import Gtk from 'gi://Gtk?version=4.0';
import Pango from 'gi://Pango';
import System from 'system';

import * as Progress from './progress.js';

Gio._promisify(Gio.DataInputStream.prototype, 'read_line_async', 'read_line_finish');
Gio._promisify(Gio.Subprocess.prototype, 'wait_async');

const HERE = GLib.path_get_dirname(GLib.filename_from_uri(import.meta.url)[0]);
const DOT = GLib.build_filenamev([GLib.get_home_dir(), '.local', 'bin', 'dot']);
const RUNTIME = GLib.get_user_runtime_dir();
const MARK = GLib.build_filenamev([RUNTIME, 'dotfiles-update.pid']);
const PROGRESS = GLib.build_filenamev([RUNTIME, 'dotfiles-update.progress']);
const PACKAGES = 'Fedora packages';
const LOG_LINES = 5000;

function read(path) {
    try {
        return new TextDecoder().decode(GLib.file_get_contents(path)[1]);
    } catch {
        return '';
    }
}

function updateRuns() {
    const pid = parseInt(read(MARK));
    return pid > 0 && GLib.file_test(`/proc/${pid}`, GLib.FileTest.EXISTS);
}

// what dot update says begins in lower case, as it follows "warning:" there
const sentence = text => text.charAt(0).toUpperCase() + text.slice(1);

function pill(label, callback, style) {
    const button = new Gtk.Button({label, halign: Gtk.Align.CENTER, css_classes: ['pill', ...style ?? []]});
    button.connect('clicked', callback);
    return button;
}

// one step of the update, with what became of it
const StepRow = GObject.registerClass(
class StepRow extends Adw.ActionRow {
    _init(name) {
        super._init({title: name, use_markup: false});
        this._mark = new Adw.Bin({width_request: 16, valign: Gtk.Align.CENTER});
        this.add_prefix(this._mark);
        this._state = null;
    }

    show_state(state, detail) {
        this.subtitle = state === 'skipped' ? 'Not set up on this computer'
            : state === 'warned' ? 'Had a problem' : detail;
        if (state === this._state)
            return;
        this._state = state;
        const [icon, style, label] = {
            done: ['object-select-symbolic', 'success', 'Done'],
            warned: ['dialog-warning-symbolic', 'warning', 'Had a problem'],
            failed: ['dialog-error-symbolic', 'error', 'Failed'],
            skipped: ['list-remove-symbolic', 'dim-label', 'Skipped'],
        }[state] ?? [];
        if (state === 'now')
            this._mark.child = new Adw.Spinner();
        else if (icon)
            this._mark.child = new Gtk.Image({icon_name: icon, css_classes: [style], tooltip_text: label});
        else
            this._mark.child = null;
        if (state === 'waiting')
            this.add_css_class('dim-label');
        else
            this.remove_css_class('dim-label');
    }
});

const Window = GObject.registerClass(
class Window extends Adw.ApplicationWindow {
    _init(application) {
        super._init({
            application, title: 'Update', default_width: 460, default_height: 640,
            width_request: 360, height_request: 480,
        });
        this._rows = [];
        this._names = '';
        this._stack = new Gtk.Stack({transition_type: Gtk.StackTransitionType.CROSSFADE, vexpand: true});
        this._stack.add_named(this._buildPassword(), 'password');
        this._stack.add_named(this._buildProgress(), 'progress');
        this._apps = new Adw.Bin();
        this._stack.add_named(this._apps, 'apps');
        this._result = new Adw.Bin();
        this._stack.add_named(this._result, 'result');
        const view = new Adw.ToolbarView({content: this._stack});
        view.add_top_bar(new Adw.HeaderBar());
        this.content = view;
        this._stack.visible_child_name = 'progress';
    }

    get page() {
        return this._stack.visible_child_name;
    }

    _buildPassword() {
        this._entry = new Adw.PasswordEntryRow({title: 'Password'});
        this._entry.connect('entry-activated', () => this._submit());
        const group = new Adw.PreferencesGroup();
        group.add(this._entry);
        this._wrong = new Gtk.Label({
            label: 'That password didn’t work. Try again.',
            css_classes: ['error'], wrap: true, visible: false,
        });
        const box = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL, spacing: 18});
        box.append(group);
        box.append(this._wrong);
        box.append(pill('Update', () => this._submit(), ['suggested-action']));
        return new Adw.StatusPage({
            icon_name: 'view-refresh-symbolic',
            title: 'Update This Computer',
            description: 'Enter the password you log in with. It’s used for this update and isn’t saved.',
            child: new Adw.Clamp({maximum_size: 340, child: box}),
        });
    }

    _buildProgress() {
        const box = new Gtk.Box({
            orientation: Gtk.Orientation.VERTICAL, spacing: 18,
            margin_top: 6, margin_bottom: 18, margin_start: 18, margin_end: 18,
        });

        const heading = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL, spacing: 6});
        this._title = new Gtk.Label({css_classes: ['title-2'], wrap: true, justify: Gtk.Justification.CENTER});
        this._bar = new Gtk.ProgressBar({margin_top: 6});
        this._bar.update_property([Gtk.AccessibleProperty.LABEL], ['Update progress']);
        this._count = new Gtk.Label({css_classes: ['dim-label', 'numeric']});
        heading.append(this._title);
        heading.append(this._bar);
        heading.append(this._count);
        box.append(heading);

        this._list = new Gtk.ListBox({
            selection_mode: Gtk.SelectionMode.NONE, css_classes: ['boxed-list'], valign: Gtk.Align.START,
            margin_top: 3, margin_bottom: 3, margin_start: 3, margin_end: 3,
        });
        this._scroll = new Gtk.ScrolledWindow({
            child: this._list, vexpand: true, hscrollbar_policy: Gtk.PolicyType.NEVER,
        });
        box.append(this._scroll);

        this.log = new Gtk.TextBuffer();
        this._logView = new Gtk.TextView({
            buffer: this.log, editable: false, cursor_visible: false, monospace: true,
            wrap_mode: Gtk.WrapMode.WORD_CHAR,
            top_margin: 9, bottom_margin: 9, left_margin: 9, right_margin: 9,
        });
        const details = new Gtk.Expander({
            label: 'Details',
            child: new Gtk.ScrolledWindow({
                child: this._logView, height_request: 200, margin_top: 9, css_classes: ['card'],
                overflow: Gtk.Overflow.HIDDEN,
            }),
        });
        box.append(details);
        box.append(new Gtk.Label({
            label: 'You can close this window. The update carries on.',
            css_classes: ['dim-label', 'caption'], wrap: true, justify: Gtk.Justification.CENTER,
        }));
        return box;
    }

    reset() {
        this.log.text = '';
        this._names = '';
        this.show_progress(Progress.parse(''), '');
        this._stack.visible_child_name = 'progress';
    }

    show_progress_page() {
        this._stack.visible_child_name = 'progress';
    }

    add_line(line) {
        this.log.insert(this.log.get_end_iter(), `${line}\n`, -1);
        if (this.log.get_line_count() > LOG_LINES)
            this.log.delete(this.log.get_start_iter(), this.log.get_iter_at_line(LOG_LINES / 10)[1]);
        // the newest line stays in view, unless it's being read further up
        const {vadjustment} = this._logView;
        if (vadjustment.value + vadjustment.page_size >= vadjustment.upper - 60) {
            GLib.idle_add(GLib.PRIORITY_LOW, () => {
                vadjustment.value = vadjustment.upper;
                return GLib.SOURCE_REMOVE;
            });
        }
    }

    show_progress(progress, detail) {
        const names = JSON.stringify(progress.steps.map(step => step.name));
        if (names !== this._names) {
            this._names = names;
            this._list.remove_all();
            this._rows = progress.steps.map(step => new StepRow(step.name));
            this._rows.forEach(row => this._list.append(row));
        }
        this._list.visible = this._rows.length > 0;
        progress.steps.forEach((step, i) =>
            this._rows[i].show_state(step.state, step.state === 'now' ? detail : ''));

        if (progress.finished) {
            this._title.label = 'Finishing';
            this._bar.fraction = 1;
            this._count.label = '';
        } else if (progress.total) {
            this._title.label = `Updating ${progress.current}`;
            this._bar.fraction = (progress.number - 1) / progress.total;
            this._count.label = `Step ${progress.number} of ${progress.total}`;
        } else if (progress.closing) {
            this._title.label = `Closing ${progress.closing}`;
            this._bar.pulse();
            this._count.label = 'Save your work if you’re asked to';
        } else {
            this._title.label = 'Getting Ready';
            this._bar.pulse();
            this._count.label = 'Looking for what’s new';
        }
        if (this._shown !== progress.number) {
            this._shown = progress.number;
            this._reveal(this._rows[progress.number - 1]);
        }
    }

    // the current step, kept near the middle of the list
    _reveal(row) {
        if (!row)
            return;
        GLib.idle_add(GLib.PRIORITY_LOW, () => {
            const [ok, bounds] = row.compute_bounds(this._list);
            const {vadjustment} = this._scroll;
            if (ok) {
                new Adw.TimedAnimation({
                    widget: this._scroll, value_from: vadjustment.value, duration: 250,
                    value_to: Math.max(0, bounds.get_y() - vadjustment.page_size / 2 + bounds.get_height()),
                    target: Adw.PropertyAnimationTarget.new(vadjustment, 'value'),
                }).play();
            }
            return GLib.SOURCE_REMOVE;
        });
    }

    ask_password(wrong, answer) {
        this._answer = answer;
        this._entry.text = '';
        this._wrong.visible = wrong;
        this._stack.visible_child_name = 'password';
        this._entry.grab_focus();
    }

    _submit() {
        const password = this._entry.text;
        if (!password || !this._answer)
            return;
        this._entry.text = '';
        const answer = this._answer;
        this._answer = null;
        this._stack.visible_child_name = 'progress';
        answer(password);
    }

    // the apps some steps wait for, to close or to leave open
    ask_apps(apps, again, answer) {
        const choose = reply => {
            this._stack.visible_child_name = 'progress';
            answer(reply);
        };
        const one = apps.length === 1;
        const group = new Adw.PreferencesGroup();
        for (const app of apps)
            group.add(new Adw.ActionRow({title: app, use_markup: false}));
        const box = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL, spacing: 12});
        box.append(group);
        const close = pill(again ? 'Try Again' : 'Close and Continue', () => choose('close'), ['suggested-action']);
        close.margin_top = 12;
        box.append(close);
        box.append(pill('Leave Open', () => choose('leave')));
        this._apps.child = new Adw.StatusPage({
            icon_name: 'dialog-question-symbolic',
            title: GLib.markup_escape_text(again ? 'Still Open' : one ? `Close ${apps[0]}?` : 'Close These Apps?', -1),
            description: again
                ? `Look for a window asking you to save, and answer it. Then try again, or leave ${one ? 'it' : 'them'} open.`
                : `Parts of the update are skipped while ${one ? 'it’s' : 'they’re'} open. You can save your work first.`,
            child: new Adw.Clamp({maximum_size: 340, child: box}),
        });
        this._stack.visible_child_name = 'apps';
        close.grab_focus();
    }

    show_result({icon, title, description, problems = [], todos = [], again, copy}) {
        const lists = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL, spacing: 24});
        for (const [heading, lines] of [['What went wrong', problems], ['Left for you', todos]]) {
            if (!lines.length)
                continue;
            const group = new Adw.PreferencesGroup({title: heading});
            for (const line of lines)
                group.add(new Adw.ActionRow({title: sentence(line), use_markup: false, title_selectable: true}));
            lists.append(group);
        }
        const full = lists.get_first_child() !== null;
        const status = new Adw.StatusPage({
            icon_name: icon, title, description: GLib.markup_escape_text(description, -1), vexpand: true,
            child: full ? new Adw.Clamp({maximum_size: 400, child: lists}) : null,
        });
        if (full)
            status.add_css_class('compact');

        // below what scrolls, so they're always there to press
        const buttons = new Gtk.Box({
            spacing: 12, halign: Gtk.Align.CENTER,
            margin_top: 12, margin_bottom: 24, margin_start: 18, margin_end: 18,
        });
        if (copy) {
            const button = pill('Copy Details', () => {
                this.get_clipboard().set(this.log.text);
                button.label = 'Copied';
            });
            buttons.append(button);
        }
        buttons.append(again
            ? pill('Try Again', again, ['suggested-action'])
            : pill('Close', () => this.close(), ['suggested-action']));

        const page = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL});
        page.append(status);
        page.append(buttons);
        this._result.child = page;
        this._stack.visible_child_name = 'result';
    }
});

const Updater = GObject.registerClass(
class Updater extends Adw.Application {
    _init() {
        super._init({application_id: 'dotfiles.Updater'});
        this._running = false;
        this._asked = 0;
        this._connection = null;
        this._question = null;
    }

    vfunc_startup() {
        super.vfunc_startup();
        // what a click on a notification does: without it gnome would start the app, and so an update
        const show = new Gio.SimpleAction({name: 'show'});
        show.connect('activate', () => this.activate());
        this.add_action(show);
        this._listen();
    }

    vfunc_activate() {
        if (!this._window) {
            this._window = new Window(this);
            this._window.connect('close-request', () => this._closed());
            this._start();
        }
        this.withdraw_notification('update');
        this._window.present();
    }

    vfunc_shutdown() {
        this._services?.forEach(service => service.stop());
        GLib.unlink(this._socket);
        GLib.unlink(this._appsSocket);
        GLib.rmdir(this._folder);
        super.vfunc_shutdown();
    }

    // the sockets askpass.py asks for the password and about open apps on, in a folder only you can open
    _listen() {
        this._folder = GLib.build_filenamev([RUNTIME, `dotfiles-updater-${new Gio.Credentials().get_unix_pid()}`]);
        GLib.mkdir_with_parents(this._folder, 0o700);
        this._socket = GLib.build_filenamev([this._folder, 'askpass']);
        this._appsSocket = GLib.build_filenamev([this._folder, 'apps']);
        this._services = [[this._socket, connection => this._askPassword(connection)],
            [this._appsSocket, connection => this._askApps(connection)]].map(([path, ask]) => {
            const service = new Gio.SocketService();
            service.add_address(Gio.UnixSocketAddress.new(path),
                Gio.SocketType.STREAM, Gio.SocketProtocol.DEFAULT, null);
            service.connect('incoming', (_service, connection) => {
                if (this._running && !this._connection && !this._question)
                    ask(connection);
                else
                    connection.close(null);
                return true;
            });
            service.start();
            return service;
        });
    }

    _askPassword(connection) {
        this._connection = connection;
        this._asked++;
        this._window.ask_password(this._asked > 1, password => {
            this._reply(new TextEncoder().encode(`${password}\n`));
        });
        if (!this._window.visible)
            this._notifyPassword();
    }

    _askApps(connection) {
        const {apps} = this._read();
        this._question = connection;
        // past the password, so one asked for later begins again as a first
        this._begun = true;
        this._asked = 0;
        // closed, the window has nobody to ask, so the apps stay open
        if (!apps.length || !this._window.visible)
            this._answerApps('leave');
        else
            this._window.ask_apps(apps, this._askedApps, reply => this._answerApps(reply));
        this._askedApps = true;
    }

    _answerApps(reply) {
        const connection = this._question;
        this._question = null;
        if (connection)
            this._send(connection, new TextEncoder().encode(`${reply}\n`));
    }

    _notifyPassword() {
        this._notify('Your password is needed', 'The update is waiting for it.');
    }

    // hands sudo its answer; none at all means the update was called off
    _reply(bytes) {
        const connection = this._connection;
        this._connection = null;
        this._send(connection, bytes);
    }

    _send(connection, bytes) {
        try {
            if (bytes)
                connection.get_output_stream().write_all(bytes, null);
            connection.close(null);
        } catch (e) {
            console.warn(`couldn't answer the update: ${e.message}`);
        }
    }

    async _start() {
        if (updateRuns()) {
            this._window.show_result({
                icon: 'view-refresh-symbolic',
                title: 'Already Updating',
                description: 'An update started in a terminal is still running. You can follow it there.',
            });
            return;
        }
        this._running = true;
        this._cancelled = false;
        this._asked = 0;
        this._begun = false;
        this._askedApps = false;
        this._detail = '';
        this._installing = false;
        this._lastLine = '';
        GLib.unlink(PROGRESS);
        this._window.reset();
        this.hold();
        const inhibitor = this.inhibit(this._window,
            Gtk.ApplicationInhibitFlags.LOGOUT | Gtk.ApplicationInhibitFlags.SUSPEND, 'An update is running');
        const timer = GLib.timeout_add(GLib.PRIORITY_DEFAULT, 250, () => {
            this._window.show_progress(this._read(), this._detail);
            return GLib.SOURCE_CONTINUE;
        });

        let worked = false;
        try {
            const launcher = new Gio.SubprocessLauncher({
                flags: Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_MERGE,
            });
            launcher.set_cwd(GLib.get_home_dir());
            launcher.setenv('DOT_ASKPASS', GLib.build_filenamev([HERE, 'askpass.py']), true);
            launcher.setenv('DOT_ASKPASS_SOCKET', this._socket, true);
            launcher.setenv('DOT_APPS_SOCKET', this._appsSocket, true);
            // nothing may wait for an answer in a terminal nobody sees
            launcher.setenv('GIT_TERMINAL_PROMPT', '0', true);
            launcher.setenv('GIT_SSH_COMMAND', 'ssh -o BatchMode=yes', true);
            launcher.setenv('TERM', 'dumb', true);
            const process = launcher.spawnv([GLib.build_filenamev([HERE, 'hidden-terminal.py']), DOT, 'update']);
            await this._readOutput(process.get_stdout_pipe());
            await process.wait_async(null);
            worked = process.get_successful();
        } catch (e) {
            this._addLine(e.message);
        }

        GLib.source_remove(timer);
        if (inhibitor)
            this.uninhibit(inhibitor);
        this._running = false;
        if (this._connection)
            this._reply(null);
        this._answerApps('leave');
        if (this._cancelled)
            this._window.destroy();
        else
            this._finish(worked);
        this.release();
    }

    async _readOutput(pipe) {
        const stream = new Gio.DataInputStream({base_stream: pipe});
        const decoder = new TextDecoder();
        for (;;) {
            const [bytes] = await stream.read_line_async(GLib.PRIORITY_DEFAULT, null);
            if (bytes === null)
                return;
            this._addLine(Progress.clean(decoder.decode(bytes)));
        }
    }

    _addLine(line) {
        this._window.add_line(line);
        if (line.trim())
            this._lastLine = line.trim();
        if (this._current !== PACKAGES)
            return;
        if (line.startsWith('Running transaction'))
            this._installing = true;
        this._detail = Progress.packageCount(line, this._installing) || this._detail;
    }

    _read() {
        const progress = Progress.parse(read(PROGRESS));
        if (progress.current !== this._current) {
            this._current = progress.current;
            this._detail = '';
        }
        // the first password was right, so one asked for later begins again as a first
        if (progress.total && !this._begun) {
            this._begun = true;
            this._asked = 0;
        }
        return progress;
    }

    _finish(worked) {
        const progress = this._read();
        const {warnings, todos} = progress;
        const again = () => this._start();
        let result;
        if (worked && progress.finished && !warnings.length) {
            result = {
                icon: 'object-select-symbolic', title: 'You’re Up to Date',
                description: 'Everything was updated.', todos,
            };
        } else if (worked && progress.finished) {
            result = {
                icon: 'dialog-warning-symbolic', title: 'Updated, With Some Problems',
                description: 'The rest was updated. Trying again later often fixes these.',
                problems: warnings, todos, again, copy: true,
            };
        } else if (this._asked && !progress.total) {
            result = {
                icon: 'dialog-password-symbolic', title: 'That Password Didn’t Work',
                description: 'The update hasn’t started. Use the password you log in with.', again,
            };
        } else {
            result = {
                icon: 'dialog-error-symbolic', title: 'The Update Didn’t Finish',
                description: `It stopped at ${progress.current || 'the start'}. It’s safe to try again.`,
                problems: [...warnings, progress.error || this._lastLine || 'It ended without saying why.'],
                todos, again, copy: true,
            };
        }
        this._window.show_result(result);
        if (this._window.visible)
            return;
        this._notify(result.title, result.description);
        // a plain success has said it all; anything else waits for the window to be opened again
        if (result.again || todos.length)
            this.hold_result();
        else
            this._window.destroy();
    }

    // keeps the app, and so the result, until it's been seen
    hold_result() {
        this.hold();
        const id = this._window.connect('show', () => {
            this._window.disconnect(id);
            this.release();
        });
    }

    _closed() {
        // at the first password nothing has begun, so closing calls it off
        if (this._connection && !this._read().total) {
            this._cancelled = true;
            this._reply(null);
            this._window.visible = false;
            return true;
        }
        if (this._running) {
            this._window.visible = false;
            if (this._question) {
                this._window.show_progress_page();
                this._answerApps('leave');
            }
            if (this._connection)
                this._notifyPassword();
            return true;
        }
        return false;
    }

    _notify(title, body) {
        const notification = Gio.Notification.new(title);
        notification.set_body(body);
        notification.set_default_action('app.show');
        this.send_notification('update', notification);
    }
});

GLib.set_application_name('Dotfiles Updater');
System.exit(await new Updater().runAsync([System.programInvocationName, ...ARGV]));
