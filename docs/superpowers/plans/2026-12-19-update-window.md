# A window for updates: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** Update now runs `dot update` in a window that shows its steps, in place of a terminal.

**Architecture:** `update.sh` writes its progress to a file as it goes. `updater.js`, a libadwaita app, runs it in a hidden terminal and shows that file; the extension reads the same file for its menu. An askpass program passes the password from the window to sudo.

**Tech stack:** bash; GJS, GTK 4 and libadwaita 1.10; Python's `pty`.

**Spec:** `docs/superpowers/specs/2026-12-19-update-window-design.md`

## Global constraints

- In a terminal, `dot update` prints and asks what it did before.
- The password is never in a file, an argument or the environment.
- The app's id is `dotfiles.Updater`; no owner's name. The words are for people who don't use a terminal.

## Review focus

- A second update beside a running one: it writes nothing into the first one's progress. (Task 1)
- A wrong password, then a right one; three wrong ones; the window closed at the password. (Task 3)
- A step that warns and carries on: the end isn't a success. (Tasks 2, 3)
- The update started again after its pull: the steps begin afresh, and none is listed twice. (Task 2)
- Colours, progress bars and cursor moves in what dnf prints: Details is readable. (Task 2)

### Task 1: `dot update` says where it is

**Files:** `lib.sh`, `update.sh`, `fedora/steps.sh`, `fedora/system.sh`; tests in `test_gnome.sh`, `test_steps.sh`.

**Produces:**
- `$XDG_RUNTIME_DIR/dotfiles-update.progress`, lines of `<word>\t<text>`: `start` (`window` when the window runs it), `plan <name>`, `step <name>`, `skip`, `warn`, `todo`, `error`, `finished`.
- `UPDATE_STEPS`, `<function>|<name>` in order, which fedora's `os_update` runs through `run_steps`.
- `DOT_ASKPASS`: with it set, `as_root` and `keep_sudo` use `sudo -A` with that program.

- [x] Tests, see them fail, implement, see them pass.

### Task 2: reading it

**Files:** `progress.js` in the extension's folder; tests in `tests/gnome_state.js`.

**Produces:** `parse(text)` to `{window, steps: [{name, state}], number, total, current, warnings, todos, error, finished}`, where `state` is `waiting`, `now`, `done`, `warned` or `skipped`; `clean(line)`; `packageCount(line, installing)`.

- [x] Tests, see them fail, implement, see them pass.

### Task 3: the window

**Files:** `updater.js`, `askpass.py`, `hidden-terminal.py` in the extension's folder; `.local/bin/dotfiles-updater`; `.local/share/applications/dotfiles.Updater.desktop`.

- [x] Try it in a headless GNOME Shell with a stand-in `dot`, each case in Review focus, with screenshots.

### Task 4: the icon opens it

**Files:** `extension.js`; `run` leaves `dotfiles-updates`; README, CHANGELOG.

- [x] Try the menu with an update from the window and from a terminal. Run every test and shellcheck.
