// extension.js: an icon in the top bar with what dot update would bring. the checks are dotfiles-updates',
// in a process of its own; this shows the file it writes, and opens updater.js, the window that updates

import Clutter from 'gi://Clutter';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import Gio from 'gi://Gio';
import Pango from 'gi://Pango';
import Shell from 'gi://Shell';
import St from 'gi://St';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';

import * as Progress from './progress.js';
import * as State from './state.js';

Gio._promisify(Gio.Subprocess.prototype, 'wait_check_async');
Gio._promisify(Gio.File.prototype, 'load_contents_async');

const CHECKER = GLib.build_filenamev([GLib.get_home_dir(), '.local', 'bin', 'dotfiles-updates']);
const STATE = GLib.build_filenamev([GLib.get_user_cache_dir(), 'dotfiles-updates', 'state.json']);
// there while dot update runs, with its pid (update_mark, in lib.sh)
const MARK = GLib.build_filenamev([GLib.get_user_runtime_dir(), 'dotfiles-update.pid']);
// how far that update is, a line at a time (progress, in lib.sh)
const PROGRESS = GLib.build_filenamev([GLib.get_user_runtime_dir(), 'dotfiles-update.progress']);
const UPDATER = 'dotfiles.Updater.desktop';
const TITLES = {dotfiles: 'Dotfiles', packages: 'Fedora packages', flatpaks: 'Flatpaks'};

// dot update asks gnome to close an app's windows through this, as no other program may (shared/open-apps.sh)
const BUS_PATH = '/dotfiles/Updates';
const BUS = `<node><interface name="dotfiles.Updates">
  <method name="CloseWindows"><arg type="au" name="pids" direction="in"/></method>
</interface></node>`;

const LOGIN_DELAY = 30;
const TICK = 10 * 60;

// gnome turns extensions off and on again around the lock screen, which isn't a login
let checkedSinceLogin = false;
// so an update that ends behind the lock screen is still followed by a check
let updateSeen = false;

const now = () => Math.floor(Date.now() / 1000);

// a label at the right end of a menu row
function detail(item) {
    const label = new St.Label({
        style_class: 'dotfiles-updates-detail',
        x_expand: true,
        x_align: Clutter.ActorAlign.END,
        y_align: Clutter.ActorAlign.CENTER,
    });
    item.add_child(label);
    return label;
}

// a menu row that does its work without closing the menu
const StayOpenItem = GObject.registerClass(
class StayOpenItem extends PopupMenu.PopupMenuItem {
    _init(text, callback) {
        super._init(text);
        this._callback = callback;
    }

    activate() {
        this._callback();
    }
});

const Indicator = GObject.registerClass(
class Indicator extends PanelMenu.Button {
    _init() {
        super._init(0.5, 'Dotfiles updates');

        this._state = null;
        this._checking = false;
        this._checkAgain = false;
        this._timers = new Set();
        this._cancellable = new Gio.Cancellable();

        const box = new St.BoxLayout({style_class: 'panel-status-indicators-box'});
        box.add_child(new St.Icon({
            icon_name: 'view-refresh-symbolic',
            style_class: 'system-status-icon',
        }));
        this._count = new St.Label({y_align: Clutter.ActorAlign.CENTER, visible: false});
        box.add_child(this._count);
        this.add_child(box);

        this._buildMenu();

        this._monitors = [[MARK, () => this._syncUpdating()], [PROGRESS, () => this._showUpdate()]]
            .map(([path, callback]) => {
                const monitor = Gio.File.new_for_path(path).monitor_file(Gio.FileMonitorFlags.NONE, null);
                monitor.connect('changed', callback);
                return monitor;
            });
        this._updating = this._updateRuns();
        const ended = updateSeen && !this._updating;
        updateSeen = this._updating;

        this._show();
        this._load();
        if (ended)
            this._check();
        this._after(LOGIN_DELAY, () => {
            if (!checkedSinceLogin || State.isDue(this._state, now()))
                this._check();
            return GLib.SOURCE_REMOVE;
        });
        // a short tick by the wall clock, as a long timer stands still while the computer sleeps
        this._after(TICK, () => {
            this._syncUpdating();
            if (State.isDue(this._state, now()))
                this._check();
            return GLib.SOURCE_CONTINUE;
        });
    }

    _buildMenu() {
        this.menu.box.add_style_class_name('dotfiles-updates-menu');

        this._title = new PopupMenu.PopupMenuItem('', {reactive: false, can_focus: false});
        this._title.label.add_style_class_name('dotfiles-updates-title');
        this._title.remove_style_pseudo_class('insensitive');
        this.menu.addMenuItem(this._title);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        // the dotfiles' own update is one, with the changelog to say what's in it; the others are lists
        const own = this.menu.addAction(TITLES.dotfiles, () => this._openChangelog());
        this._own = {row: own, label: detail(own)};
        this._rows = {};
        for (const name of ['packages', 'flatpaks']) {
            const row = new PopupMenu.PopupSubMenuMenuItem(TITLES[name]);
            const label = new St.Label({
                style_class: 'dotfiles-updates-detail',
                y_align: Clutter.ActorAlign.CENTER,
            });
            // before the arrow, which comes last
            row.insert_child_at_index(label, row.get_n_children() - 1);
            this.menu.addMenuItem(row);
            this._rows[name] = {row, label, shown: null};
        }
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        this._update = this.menu.addAction('Update now', () => this._openUpdater());
        this._again = new StayOpenItem('Check again', () => this._check(['--refresh']));
        this._checked = detail(this._again);
        this.menu.addMenuItem(this._again);
        this.menu.addAction('Modules…', () => this._openModules());
        this._news = this.menu.addAction("What's new", () => this._openChangelog());

        this.menu.connect('open-state-changed', (_menu, open) => {
            if (!open)
                return;
            // an update run or killed since the last check shows at once
            this._syncUpdating();
            this._show();
            if (!this._checking && !this._updating)
                this._run(['local']);
        });
    }

    _after(seconds, callback) {
        const id = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, seconds, () => {
            const again = callback();
            if (again === GLib.SOURCE_REMOVE)
                this._timers.delete(id);
            return again;
        });
        this._timers.add(id);
    }

    // an update that was killed leaves its mark behind, so the process has to be there too
    _updateRuns() {
        try {
            const [, bytes] = GLib.file_get_contents(MARK);
            const pid = parseInt(new TextDecoder().decode(bytes));
            return pid > 0 && GLib.file_test(`/proc/${pid}`, GLib.FileTest.EXISTS);
        } catch {
            return false;
        }
    }

    _syncUpdating() {
        const updating = this._updateRuns();
        if (updating === this._updating)
            return;
        this._updating = updating;
        updateSeen = updating;
        this._show();
        if (!updating)
            this._check();
    }

    // one check at a time; one asked for during another runs after it
    async _check(args = []) {
        if (this._updating)
            return;
        if (this._checking) {
            this._checkAgain = true;
            return;
        }
        checkedSinceLogin = true;
        this._checking = true;
        this._show();
        await this._run(['check', ...args]);
        if (this._cancellable.is_cancelled())
            return;
        this._checking = false;
        this._show();
        if (this._checkAgain) {
            this._checkAgain = false;
            this._check();
        }
    }

    async _run(args) {
        try {
            const process = Gio.Subprocess.new([CHECKER, ...args],
                Gio.SubprocessFlags.STDOUT_SILENCE | Gio.SubprocessFlags.STDERR_SILENCE);
            await process.wait_check_async(this._cancellable);
        } catch (e) {
            if (!this._cancellable.is_cancelled())
                console.warn(`dotfiles-updates ${args[0]}: ${e.message}`);
        }
        await this._load();
    }

    async _load() {
        try {
            const [bytes] = await Gio.File.new_for_path(STATE).load_contents_async(this._cancellable);
            this._state = State.parse(new TextDecoder().decode(bytes));
        } catch {
            // no check has finished yet
        }
        if (!this._cancellable.is_cancelled())
            this._show();
    }

    _show() {
        const waiting = State.total(this._state);
        this._count.text = `${waiting}`;
        this._count.visible = waiting > 0;

        this._title.label.text = State.titleText(this._state);
        this._own.label.text = State.rowText(this._state?.dotfiles);
        this._own.row.setSensitive(!!this._state?.dotfiles?.items.length);
        for (const name in this._rows)
            this._showRow(this._rows[name], this._state?.[name]);

        this._showUpdate();
        this._checked.text = this._checking ? 'checking…' : State.checkedText(this._state, now());
        this._again.setSensitive(!this._checking && !this._updating);
        this._news.setSensitive(!!this._state?.changelog);
    }

    _showRow(entry, source) {
        const {row, label} = entry;
        label.text = State.rowText(source);
        const items = source?.items ?? [];
        // an open list that hasn't changed stays as it is, where it's scrolled to
        const shown = JSON.stringify(items);
        if (entry.shown === shown)
            return;
        entry.shown = shown;
        row.menu.removeAll();
        for (const text of items) {
            const item = new PopupMenu.PopupMenuItem(text, {activate: false});
            item.label.add_style_class_name('dotfiles-updates-item');
            item.label.clutter_text.ellipsize = Pango.EllipsizeMode.END;
            row.menu.addMenuItem(item);
        }
        row.setSensitive(items.length > 0);
    }

    // the button, or while an update runs how far it is; one in a window can be gone back to
    _showUpdate() {
        let label = 'Update now', open = true;
        if (this._updating) {
            let progress = Progress.parse('');
            try {
                progress = Progress.parse(new TextDecoder().decode(GLib.file_get_contents(PROGRESS)[1]));
            } catch {
                // it has only just begun
            }
            label = progress.total ? `Updating… ${progress.number} of ${progress.total}` : 'Updating…';
            open = progress.window;
        }
        this._update.label.text = label;
        this._update.setSensitive(open);
    }

    _openUpdater() {
        const app = Shell.AppSystem.get_default().lookup_app(UPDATER);
        if (app)
            app.activate();
        else
            Main.notifyError("Couldn't open the update window", 'Run dot update in a terminal instead.');
    }

    _openModules() {
        const app = Shell.AppSystem.get_default().lookup_app(UPDATER);
        if (app)
            app.launch_action('modules', global.get_current_time(), -1);
        else
            Main.notifyError("Couldn't open the modules", 'Run dot modules in a terminal instead.');
    }

    _openChangelog() {
        try {
            Gio.AppInfo.launch_default_for_uri(this._state.changelog, global.create_app_launch_context(0, -1));
        } catch (e) {
            Main.notifyError("Couldn't open the changelog", e.message);
        }
    }

    destroy() {
        this._cancellable.cancel();
        this._monitors.forEach(monitor => monitor.cancel());
        for (const id of this._timers)
            GLib.source_remove(id);
        this._timers.clear();
        super.destroy();
    }
});

export default class DotfilesUpdates extends Extension {
    enable() {
        this._indicator = new Indicator();
        Main.panel.addToStatusArea(this.uuid, this._indicator);
        this._bus = Gio.DBusExportedObject.wrapJSObject(BUS, this);
        this._bus.export(Gio.DBus.session, BUS_PATH);
    }

    // what their close buttons do; a window that's still there is probably asking to save, so it's shown
    CloseWindows(pids) {
        const windows = () => global.get_window_actors().map(actor => actor.meta_window)
            .filter(window => pids.includes(window.get_pid()));
        windows().filter(window => !window.get_transient_for())
            .forEach(window => window.delete(global.get_current_time()));
        if (this._shower)
            GLib.source_remove(this._shower);
        this._shower = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 2, () => {
            this._shower = null;
            const [window] = windows();
            if (window)
                Main.activateWindow(window);
            return GLib.SOURCE_REMOVE;
        });
    }

    disable() {
        this._bus?.unexport();
        this._bus = null;
        if (this._shower)
            GLib.source_remove(this._shower);
        this._shower = null;
        this._indicator?.destroy();
        this._indicator = null;
    }
}
