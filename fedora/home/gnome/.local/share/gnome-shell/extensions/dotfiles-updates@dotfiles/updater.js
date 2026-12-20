// updater.js: the update window. it runs dot update in a hidden terminal, shows the progress dot update
// writes, and hands sudo the password. closed, it carries on out of sight until the update ends. with
// --modules it's a list of switches first, and what it runs is dot modules

import Adw from 'gi://Adw?version=1';
import Gdk from 'gi://Gdk?version=4.0';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import Gio from 'gi://Gio';
import Gtk from 'gi://Gtk?version=4.0';
import Pango from 'gi://Pango';
import System from 'system';

import * as Progress from './progress.js';

Gio._promisify(Gio.DataInputStream.prototype, 'read_line_async', 'read_line_finish');
Gio._promisify(Gio.Subprocess.prototype, 'wait_async');
Gio._promisify(Gio.Subprocess.prototype, 'communicate_utf8_async');

// modules.js, once the switches are opened: a file this new is linked into ~ by the update that brings it, which
// this window has to be able to run without it
let Modules = null;

const HERE = GLib.path_get_dirname(GLib.filename_from_uri(import.meta.url)[0]);
const DOT = GLib.build_filenamev([GLib.get_home_dir(), '.local', 'bin', 'dot']);
const RUNTIME = GLib.get_user_runtime_dir();
const MARK = GLib.build_filenamev([RUNTIME, 'dotfiles-update.pid']);
const PROGRESS = GLib.build_filenamev([RUNTIME, 'dotfiles-update.progress']);
const PACKAGES = 'Fedora packages';
// a module's icon: the app's own, by name or by file, for one that isn't installed the one flathub has, and else a plain one
const FLATHUB = [GLib.get_user_data_dir(), '/var/lib'].flatMap(root => ['x86_64', 'aarch64'].map(arch =>
    `${root}/flatpak/appstream/flathub/${arch}/active/icons/64x64`));
const ICONS = {
    'programming/languages': {plain: 'utilities-terminal'},
    'programming/vscodium': {name: 'vscodium', flathub: 'com.vscodium.codium', plain: 'text-editor'},
    'programming/chromium': {name: 'chromium-browser', flathub: 'org.chromium.Chromium', plain: 'web-browser'},
    'game-dev/godot': {name: 'godot', flathub: 'org.godotengine.Godot', plain: 'applications-games'},
    'game-dev/unity': {name: 'unityhub', flathub: 'com.unity.UnityHub', plain: 'applications-games'},
    'game-dev/unreal': {name: 'unreal-engine', plain: 'applications-games'},
    'game-dev/bevy': {plain: 'applications-engineering'},
    'game-dev/blockbench': {name: 'blockbench', flathub: 'net.blockbench.Blockbench', plain: 'applications-graphics'},
    'gaming/steam': {name: 'steam', flathub: 'com.valvesoftware.Steam', plain: 'input-gaming'},
    'gaming/lutris': {name: 'net.lutris.Lutris', flathub: 'net.lutris.Lutris', plain: 'input-gaming'},
    'gaming/heroic': {name: 'com.heroicgameslauncher.hgl', flathub: 'com.heroicgameslauncher.hgl', plain: 'input-gaming'},
    'gaming/prism': {name: 'org.prismlauncher.PrismLauncher', flathub: 'org.prismlauncher.PrismLauncher', plain: 'input-gaming'},
    'creative/blender': {name: 'blender', flathub: 'org.blender.Blender', plain: 'applications-graphics'},
    'creative/obs': {name: 'com.obsproject.Studio', flathub: 'com.obsproject.Studio', plain: 'multimedia-player'},
    'creative/handbrake': {name: 'fr.handbrake.ghb', flathub: 'fr.handbrake.ghb', plain: 'multimedia-player'},
    'creative/easyeffects': {name: 'com.github.wwmm.easyeffects', flathub: 'com.github.wwmm.easyeffects', plain: 'audio-speakers'},
    'creative/artcraft': {name: 'ai.storyteller.artcraft-launcher', plain: 'image-x-generic'},
    'social/discord': {name: 'vesktop', flathub: 'dev.vencord.Vesktop', plain: 'chat-message-new'},
    'social/spotify': {name: 'com.spotify.Client', flathub: 'com.spotify.Client', plain: 'multimedia-player'},
    'social/obsidian': {name: 'md.obsidian.Obsidian', flathub: 'md.obsidian.Obsidian', plain: 'x-office-document'},
    'look': {plain: 'preferences-desktop-appearance'},
    'claude': {plain: 'starred'},
    'local-ai': {file: `${GLib.get_home_dir()}/.local/opt/lm-studio/lm-studio.png`, plain: 'computer'},
    'rattle': {plain: 'security-high'},
};

function moduleIcon(id, size) {
    const {name, file, flathub, plain} = ICONS[id] ?? {plain: 'package-x-generic'};
    const image = new Gtk.Image({
        pixel_size: size, width_request: size, valign: Gtk.Align.CENTER, css_classes: ['module-icon'],
    });
    const from = [file, ...flathub ? FLATHUB.map(dir => `${dir}/${flathub}.png`) : []]
        .find(path => path && GLib.file_test(path, GLib.FileTest.EXISTS));
    if (name && Gtk.IconTheme.get_for_display(image.get_display()).has_icon(name)) {
        image.icon_name = name;
    } else if (from) {
        image.set_from_file(from);
    } else {
        // a plain one fills its square, where an app's has room around it
        image.icon_name = `${plain}-symbolic`;
        image.pixel_size = Math.round(size * 0.7);
    }
    return image;
}
const LOG_LINES = 5000;

// the two things it does, and how it speaks of each
const UPDATE = {
    args: ['update'],
    window: 'Update',
    password: {
        title: 'Update This Computer', button: 'Update',
        description: 'Enter the password you log in with. It’s used for this update and isn’t saved.',
    },
    step: name => `Updating ${name}`,
    ready: 'Looking for what’s new',
    closing: 'You can close this window. The update carries on.',
    inhibit: 'An update is running',
    done: ['You’re Up to Date', 'Everything was updated.'],
    problems: ['Updated, With Some Problems', 'The rest was updated. Trying again later often fixes these.'],
    failed: 'The Update Didn’t Finish',
    unstarted: 'The update hasn’t started. Use the password you log in with.',
    waiting: 'The update is waiting for it.',
};
const MODULES = {
    window: 'Modules',
    password: {
        title: 'Change Modules', button: 'Continue',
        description: 'Enter the password you log in with. It’s used for this change and isn’t saved.',
    },
    step: name => name,
    ready: 'Checking what changes',
    closing: 'You can close this window. The change carries on.',
    inhibit: 'Modules are changing',
    done: ['All Set', 'Your modules are as you picked them.'],
    problems: ['Changed, With Some Problems', 'The rest is as you picked. Run an update later to try these again.'],
    failed: 'The Change Didn’t Finish',
    unstarted: 'Nothing has changed. Use the password you log in with.',
    waiting: 'The change to your modules is waiting for it.',
};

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
            application, title: 'Update', default_width: 460, default_height: 690,
            width_request: 360, height_request: 480,
        });
        this._rows = [];
        this._names = '';
        this._job = UPDATE;
        this._stack = new Gtk.Stack({transition_type: Gtk.StackTransitionType.CROSSFADE, vexpand: true});
        // each has a header of its own, as the modules' pages have a way back in theirs
        const add = (child, name) => {
            const view = new Adw.ToolbarView({content: child});
            view.add_top_bar(new Adw.HeaderBar());
            this._stack.add_named(view, name);
        };
        add(this._buildPassword(), 'password');
        add(this._buildProgress(), 'progress');
        this._modules = new Adw.Bin();
        this._stack.add_named(this._modules, 'modules');
        this._confirm = new Adw.Bin();
        add(this._confirm, 'confirm');
        this._apps = new Adw.Bin();
        add(this._apps, 'apps');
        this._result = new Adw.Bin();
        add(this._result, 'result');
        this.content = this._stack;
        this._stack.visible_child_name = 'progress';
    }

    get page() {
        return this._stack.visible_child_name;
    }

    set job(job) {
        this._job = job;
        this.title = job.window;
        this._password.title = job.password.title;
        this._password.description = job.password.description;
        this._submitButton.label = job.password.button;
        this._closing.label = job.closing;
    }

    show_loading() {
        this._modules.child = new Adw.ToolbarView({content: new Adw.Spinner({
            width_request: 32, height_request: 32, halign: Gtk.Align.CENTER, valign: Gtk.Align.CENTER,
        })});
        this._modules.child.add_top_bar(new Adw.HeaderBar());
        this._stack.visible_child_name = 'modules';
    }

    // a page with the modules, whose apps' icons are grey while they're off, and a page for each, with a switch per app.
    // what one needs goes on with it, and off takes the ones that need it along. the bar with apply in it, what it
    // would do and why something came along, is there while there's something to apply
    show_modules(modules, apply) {
        let on = Modules.initial(modules);
        let setting = false;
        const switches = new Map();
        const icons = new Map(modules.map(module => [module.id, []]));
        const rows = new Map();
        const pages = Modules.pages(modules);

        const summary = new Gtk.Label({
            xalign: 0, wrap: true, lines: 3, ellipsize: Pango.EllipsizeMode.END,
        });
        const reason = new Gtk.Label({xalign: 0, wrap: true, visible: false, css_classes: ['dim-label', 'caption']});
        const words = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL, spacing: 3, hexpand: true, valign: Gtk.Align.CENTER});
        words.append(summary);
        words.append(reason);
        // off while it's worked out what the change takes, so a second click starts nothing
        const button = new Gtk.Button({label: 'Apply', css_classes: ['pill', 'suggested-action'], valign: Gtk.Align.CENTER});
        button.connect('clicked', async () => {
            button.sensitive = false;
            await apply([...on]);
            button.sensitive = true;
        });
        const bar = new Gtk.Box({spacing: 18, margin_top: 12, margin_bottom: 12, margin_start: 18, margin_end: 18});
        bar.append(words);
        bar.append(button);
        const nav = new Adw.NavigationView();
        const view = new Adw.ToolbarView({content: nav, bottom_bar_style: Adw.ToolbarStyle.RAISED});
        view.add_bottom_bar(bar);

        const show = next => {
            on = next;
            setting = true;
            switches.forEach((row, id) => (row.active = on.has(id)));
            setting = false;
            icons.forEach((images, id) => images.forEach(image => image[on.has(id) ? 'remove_css_class' : 'add_css_class']('module-off')));
            for (const {id, items} of pages) {
                const names = items.filter(item => on.has(item.id)).map(item => item.name);
                rows.get(id).update_property([Gtk.AccessibleProperty.DESCRIPTION], [names.length ? `${Modules.sentence(names)} on` : 'All off']);
            }
            const {added, removed} = Modules.changes(modules, on);
            summary.label = [
                added.length ? `Turns on ${Modules.sentence(added)}.` : '',
                removed.length ? `Turns off ${Modules.sentence(removed)}.` : '',
            ].filter(line => line).join('\n') || 'The last change didn’t finish. Apply carries on with it.';
            view.reveal_bottom_bars = Modules.changed(modules, on);
        };
        const turned = id => {
            if (setting)
                return;
            const {next, also} = Modules.toggle(modules, on, id);
            show(next);
            reason.label = also;
            reason.visible = also !== '';
            if (also)
                reason.announce(also, Gtk.AccessibleAnnouncementPriority.MEDIUM);
        };
        const icon = (id, size) => {
            const image = moduleIcon(id, size);
            icons.get(id).push(image);
            return image;
        };
        const page = (title, tag, group) => {
            const content = new Adw.ToolbarView({content: new Gtk.ScrolledWindow({
                hscrollbar_policy: Gtk.PolicyType.NEVER,
                child: new Adw.Clamp({
                    maximum_size: 460, child: group,
                    margin_top: 12, margin_bottom: 24, margin_start: 18, margin_end: 18,
                }),
            })});
            content.add_top_bar(new Adw.HeaderBar());
            return new Adw.NavigationPage({title, tag, child: content});
        };

        const home = new Adw.PreferencesGroup();
        nav.add(page('Modules', 'modules', home));
        for (const {id, name, items} of pages) {
            const row = new Adw.ActionRow({title: name, activatable: true, height_request: 58, use_markup: false});
            const strip = new Gtk.Box({spacing: 8, margin_end: 6});
            items.forEach(item => strip.append(icon(item.id, 24)));
            row.add_suffix(strip);
            row.add_suffix(new Gtk.Image({icon_name: 'go-next-symbolic', css_classes: ['dim-label']}));
            row.connect('activated', () => nav.push_by_tag(id));
            rows.set(id, row);
            home.add(row);

            const group = new Adw.PreferencesGroup();
            for (const item of items) {
                const choice = new Adw.SwitchRow({title: item.name, subtitle: item.what, use_markup: false});
                choice.add_prefix(icon(item.id, 32));
                choice.connect('notify::active', () => turned(item.id));
                switches.set(item.id, choice);
                group.add(choice);
            }
            nav.add(page(name, id, group));
        }
        show(on);
        this._modules.child = view;
        this._stack.visible_child_name = 'modules';
    }

    show_modules_page() {
        this._stack.visible_child_name = 'modules';
    }

    // what turning modules off takes away, before anything does
    ask_removal(names, uninstalled, go) {
        const box = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL, spacing: 12});
        if (uninstalled.length) {
            const group = new Adw.PreferencesGroup();
            const list = new Adw.ExpanderRow({
                title: uninstalled.length === 1 ? '1 thing to uninstall' : `${uninstalled.length} things to uninstall`,
            });
            for (const name of uninstalled)
                list.add_row(new Adw.ActionRow({title: name, use_markup: false}));
            group.add(list);
            box.append(group);
        }
        // with no names, it's what a change that was cut short left behind
        const button = pill(!names.length ? 'Uninstall' : uninstalled.length ? 'Turn Off and Uninstall' : 'Turn Off',
            go, ['destructive-action']);
        button.margin_top = 12;
        box.append(button);
        const back = pill('Go Back', () => this.show_modules_page());
        box.append(back);
        this._confirm.child = new Adw.StatusPage({
            icon_name: 'user-trash-symbolic', css_classes: ['compact'],
            title: GLib.markup_escape_text(names.length ? `Turn Off ${Modules.sentence(names)}?` : 'Finish Uninstalling?', -1),
            description: 'Your files, saves and projects stay. You can turn this back on at any time.',
            child: new Adw.Clamp({maximum_size: 340, child: box}),
        });
        this._stack.visible_child_name = 'confirm';
        back.grab_focus();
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
        this._submitButton = pill(UPDATE.password.button, () => this._submit(), ['suggested-action']);
        box.append(this._submitButton);
        this._password = new Adw.StatusPage({
            icon_name: 'view-refresh-symbolic',
            title: UPDATE.password.title,
            description: UPDATE.password.description,
            child: new Adw.Clamp({maximum_size: 340, child: box}),
        });
        return this._password;
    }

    _buildProgress() {
        const box = new Gtk.Box({
            orientation: Gtk.Orientation.VERTICAL, spacing: 18,
            margin_top: 6, margin_bottom: 18, margin_start: 18, margin_end: 18,
        });

        const heading = new Gtk.Box({orientation: Gtk.Orientation.VERTICAL, spacing: 6});
        this._title = new Gtk.Label({css_classes: ['title-2'], wrap: true, justify: Gtk.Justification.CENTER});
        this._bar = new Gtk.ProgressBar({margin_top: 6});
        this._bar.update_property([Gtk.AccessibleProperty.LABEL], ['Progress']);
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
        this._closing = new Gtk.Label({
            label: UPDATE.closing,
            css_classes: ['dim-label', 'caption'], wrap: true, justify: Gtk.Justification.CENTER,
        });
        box.append(this._closing);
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
            this._title.label = this._job.step(progress.current);
            this._bar.fraction = (progress.number - 1) / progress.total;
            this._count.label = `Step ${progress.number} of ${progress.total}`;
        } else if (progress.closing) {
            this._title.label = `Closing ${progress.closing}`;
            this._bar.pulse();
            this._count.label = 'Save your work if you’re asked to';
        } else {
            this._title.label = 'Getting Ready';
            this._bar.pulse();
            this._count.label = this._job.ready;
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
                : `Some steps are skipped while ${one ? 'it’s' : 'they’re'} open. You can save your work first.`,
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
        super._init({application_id: 'dotfiles.Updater', flags: Gio.ApplicationFlags.HANDLES_COMMAND_LINE});
        this._job = null;
        this._running = false;
        this._asked = 0;
        this._connection = null;
        this._question = null;
    }

    vfunc_startup() {
        super.vfunc_startup();
        // the icon of an app that's off
        const css = new Gtk.CssProvider();
        css.load_from_string(`.module-icon { transition: opacity 200ms ease-out, filter 200ms ease-out; }
            .module-off { filter: grayscale(1); opacity: 0.35; }`);
        Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
        // what a click on a notification does: without it gnome would start the app, and so an update
        const show = new Gio.SimpleAction({name: 'show'});
        show.connect('activate', () => this.activate());
        this.add_action(show);
        this._listen();
    }

    vfunc_command_line(line) {
        const modules = line.get_arguments().includes('--modules');
        this.activate();
        // whatever is at work is what it shows; otherwise each menu item gets what it asked for
        if (!this._running) {
            if (modules)
                this._openModules();
            else if (this._job !== UPDATE)
                this._start(UPDATE);
        }
        return 0;
    }

    vfunc_activate() {
        if (!this._window) {
            this._window = new Window(this);
            this._window.connect('close-request', () => this._closed());
            this._window.connect('destroy', () => (this._window = null));
        }
        this.withdraw_notification('update');
        this._window.present();
    }

    async _openModules() {
        this._job = MODULES;
        this._window.job = MODULES;
        this._window.set_default_size(460, 600);
        this._window.show_loading();
        try {
            try {
                Modules ??= await import('./modules.js');
            } catch {
                throw new Error('This part of the dotfiles isn’t set up yet. An update does that.');
            }
            const modules = JSON.parse(await this._ask(['modules', 'json']));
            this._window?.show_modules(modules, on => this._pickModules(modules, on));
        } catch (e) {
            this._window?.show_result({
                icon: 'dialog-error-symbolic', title: 'Couldn’t Open the Modules',
                description: 'Update this computer, then try again.', problems: [e.message],
            });
        }
    }

    // asks before anything is uninstalled; what's only turned on needs no second yes
    async _pickModules(modules, on) {
        const go = () => this._start({...MODULES, args: ['modules', 'set', ...on]});
        try {
            const plan = JSON.parse(await this._ask(['modules', 'plan', ...on]));
            const names = plan.removed.map(id => modules.find(module => module.id === id).name);
            if (names.length || plan.uninstalled.length)
                this._window?.ask_removal(names, plan.uninstalled, go);
            else
                go();
        } catch (e) {
            this._window?.show_result({
                icon: 'dialog-error-symbolic', title: 'Couldn’t Work Out the Change',
                description: 'Nothing has changed.', problems: [e.message], again: () => this._openModules(),
            });
        }
    }

    // what a dot command that changes nothing prints
    async _ask(args) {
        const process = Gio.Subprocess.new([DOT, ...args],
            Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_PIPE);
        const [out, error] = await process.communicate_utf8_async(null, null);
        if (!process.get_successful())
            throw new Error(Progress.clean(error.trim().split('\n').pop() ?? '') || 'It ended without saying why.');
        return out;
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
        this._notify('Your password is needed', this._job.waiting);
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

    async _start(job) {
        if (this._running)
            return;
        this._job = job;
        this._window.job = job;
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
            Gtk.ApplicationInhibitFlags.LOGOUT | Gtk.ApplicationInhibitFlags.SUSPEND, job.inhibit);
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
            const process = launcher.spawnv([GLib.build_filenamev([HERE, 'hidden-terminal.py']), DOT, ...job.args]);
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
            this._window?.destroy();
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
        const job = this._job;
        const again = () => this._start(job);
        let result;
        if (worked && progress.finished && !warnings.length) {
            result = {
                icon: 'object-select-symbolic', title: job.done[0], description: job.done[1], todos,
            };
        } else if (worked && progress.finished) {
            result = {
                icon: 'dialog-warning-symbolic', title: job.problems[0], description: job.problems[1],
                problems: warnings, todos, again: job.args[0] === 'update' ? again : null, copy: true,
            };
        } else if (this._asked && !progress.total) {
            result = {
                icon: 'dialog-password-symbolic', title: 'That Password Didn’t Work',
                description: job.unstarted, again,
            };
        } else {
            result = {
                icon: 'dialog-error-symbolic', title: job.failed,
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
