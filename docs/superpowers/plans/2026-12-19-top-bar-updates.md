# Updates in GNOME's top bar: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [x]`) syntax for tracking.

**Goal:** an icon in GNOME's top bar with what `dot update` would bring, the dotfiles' version and a button to update.

**Architecture:** `dotfiles-updates`, a bash script, checks and writes `~/.cache/dotfiles-updates/state.json`. The extension runs it and shows that file. `update.sh` keeps a pid file while it runs, which the extension watches. Both are one stow package, `fedora/home/gnome/`.

**Tech stack:** bash, jq, git, dnf5, flatpak; GJS on GNOME Shell 51.

**Spec:** `docs/superpowers/specs/2026-12-19-top-bar-updates-design.md`

## Global constraints

- uuid `dotfiles-updates@dotfiles`; `shell-version` `["51"]`; no owner's name anywhere.
- No check asks for a password or a login. A failed check never reads as "up to date".
- Nothing blocking in the shell's process. shellcheck-clean; tests use `tests/helpers.sh`.

## Review focus

- Offline, after a good check: the old items and time stay, `ok` is false. (Task 1)
- A state file cut short or not JSON: the next check starts afresh. (Task 1)
- No upstream, or no tags: not "up to date"; no version is shown. (Task 1)
- An update killed outright leaves its pid file: it doesn't count as running. (Task 3)
- `dot update` pulls and starts itself again: the mark is there throughout, and gone at the end. (Task 2)

### Task 1: the check

**Files:** create `fedora/home/gnome/.local/bin/dotfiles-updates`; test `tests/test_gnome.sh`.

**Produces:**
- `dotfiles-updates check [--refresh]`, `local` (git only, no network, times unchanged), `run` (`dot update`, then waits for Enter).
- `${XDG_CACHE_HOME:-~/.cache}/dotfiles-updates/state.json`: `{version, changelog, attempted, dotfiles, packages, flatpaks}`; the last three are `{checked: epoch|null, ok: bool, items: [string]}`.

- [x] Tests, on a real repo with an upstream in `$T` and stubs for `dnf` and `flatpak`: counts and items; a package in two architectures is listed once; each failure in Review focus; `--refresh` reaches dnf; `local` touches neither dnf nor flatpak; `run` survives a failing update.
- [x] See them fail, write the script, see them pass.

### Task 2: the mark and the steps

**Files:** modify `lib.sh`, `update.sh`, `fedora/gnome.sh`, `fedora/steps.sh`, `fedora/extensions.txt`; test `tests/test_gnome.sh`, `tests/test_steps.sh`.

**Produces:** `update_mark` (lib.sh), which writes `$XDG_RUNTIME_DIR/dotfiles-update.pid` and removes it at exit; `gnome_uninstall`, which takes the uuid out of `enabled-extensions` and removes the empty folder and the state.

- [x] Tests: the mark during and after a run, a failed run and a restart; none without `XDG_RUNTIME_DIR`; uninstall keeps the other extensions on; the uninstall order.
- [x] See them fail, implement, see them pass.

### Task 3: the extension

**Files:** create `metadata.json`, `state.js`, `extension.js`, `stylesheet.css` in `fedora/home/gnome/.local/share/gnome-shell/extensions/dotfiles-updates@dotfiles/`; test `tests/gnome_state.js`, run by `tests/test_gnome.sh` where there's `gjs`.

**Produces, in `state.js`, without imports from the shell:** `parse(text)`, `total(state)`, `titleText(state)`, `rowText(source)`, `checkedText(state, now)`, `isDue(state, now)`.

- [x] Tests for each function, one and many, never checked, failed with and without older items.
- [x] See them fail, implement, see them pass.
- [x] Try it in a headless GNOME Shell with its own home and bus: no errors in the log, a screenshot of the menu, the mark turning the button off, enable and disable twice.

### Task 4: the documents

**Files:** modify `README.md` (what you get, changing things, commands), `CHANGELOG.md`.

- [x] Describe it, and say where `shell-version` is raised. Run `tests/run.sh` and shellcheck.
