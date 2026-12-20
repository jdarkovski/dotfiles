# Picking Inside a Module Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Each app inside a module can be turned on or off by itself, in the terminal, the window and the command.

**Architecture:** A part is a line of its own in `shared/modules.txt`, with an id such as `social/discord`. `modules_on`
prints modules and parts alike, so tags, steps, removals and unfinished changes work on parts as they do on modules.
Only what's saved, and what's said, treats a whole module as one.

**Tech Stack:** bash 4, awk, jq; GJS with libadwaita for the window.

**Spec:** `docs/superpowers/specs/2026-12-20-module-parts-design.md`

## Global Constraints

- Ids are `<module>/<part>`, both `[a-z][a-z-]*`.
- A file with whole modules in it means what it did, and a computer that's set up changes nothing until someone picks.
- A part with an empty column for an OS isn't offered there.
- Never uninstall what install didn't note in `~/.local/state/dotfiles/installed`.
- Commits go to `main`, as conventional commits, with no session link.

## Review Focus

1. A choice saved before parts, `social` alone: all its parts are on, and nothing is removed. (Task 1)
2. `dot modules off social/spotify` from a whole module: the other parts stay, and the file names them. (Task 1)
3. The last part turned off: the module goes too, and so does what needs it. (Task 1)
4. Blender off in Creative while Game dev has it: it isn't uninstalled. (Task 2)
5. A part that this OS doesn't have, in the file or typed: ignored in the file, refused when typed. (Task 1)

---

### Task 1: Parts in the module functions and the command

**Files:** Modify `shared/modules.txt`, `lib.sh`, `shared/modules.sh`, `modules.sh`. Test `tests/test_modules.sh`.

**Interfaces, produced:**
- `modules_on`: the modules and parts that are on, in `modules.txt`'s order; a saved whole module brings its parts, a saved
  part its module.
- `module_list`: every id this OS has. `module_tops`: those that aren't parts. `module_parts <module>`: its parts' ids.
- `module_whole <id>...`: the ids, each module followed by its parts.
- `modules_with <id>...`: closed over parents and needs; a module given with none of its parts means all of it.
- `modules_without "<on>" <id>...`: what's left of a set with those off. Replaces `modules_needing`.
- `modules_said <on|off> <id>...`: the ids to name to a person: a whole module for its parts, else the parts.
- `modules_save <id>...`: a module whose parts are all in is one line, and otherwise its parts are.
- `module_changed <id>...`: a module counts as changed when one of its parts is.

- [ ] **Step 1: Tests.** In `tests/test_modules.sh`: the five Review Focus cases but the fourth, and
  - `modules_on` with `social/discord` saved is `social social/discord`
  - `modules_with game-dev/godot` is `programming programming/languages game-dev game-dev/godot`
  - `modules_without "$(modules_on)" programming/languages` drops `game-dev`, `claude` and `rattle`, and keeps `programming/vscodium`
  - `modules_save` writes `social` for all three parts, and `social/discord` for one
  - `modules_said on` of one new part is the part; `off` of the last one is the module
  - every need that has parts names a part, and every part's module has a line
- [ ] **Step 2:** `tests/run.sh modules` fails.
- [ ] **Step 3:** Write the functions, the lines in `modules.txt`, and `dot modules list` with parts indented under their module.
- [ ] **Step 4:** `tests/run.sh modules` passes. Commit with Task 2, as the tags and steps name these ids.

### Task 2: Tags and steps by part

**Files:** Modify the tagged lists in `shared/`, `fedora/` and `macos/`; `fedora/{modules,steps,system,apps,gnome}.sh`,
`macos/{modules,steps}.sh`, `shared/{claude,godot,unity,open-apps,toolchains}.sh`. Test `tests/test_modules.sh`,
`tests/test_lib.sh`, `tests/test_steps.sh`.

- [ ] **Step 1: Tests.** Every tag names a module without parts, or a part. With Blender off in Creative alone, it isn't in
  `modules_gone`. With `game-dev/godot` alone: Godot's plugin and server are in the lists, and Unity's, Bevy's and
  Blender's aren't. Turning on `social/discord` runs no Claude, Godot or Unity step. `change` picks the steps of one part.
- [ ] **Step 2:** They fail.
- [ ] **Step 3:** Move each tag, `for_module`, `module_on`, `module_changed` and step to its part. `nvim-light` is
  `@!programming/languages`. `gamemode`, `gamescope`, `ntsync-autoload` and the 32-bit drivers are Steam's and Lutris's.
- [ ] **Step 4:** `tests/run.sh` passes. Commit: `feat(modules): pick single apps inside a module`.

### Task 3: The terminal's list

**Files:** Modify `modules_pick`, `modules_pick_row` in `shared/modules.sh`. Test `tests/test_modules.sh`, through `tests/type.py`.

- [ ] **Step 1: Tests.** Typed keys end in the ids expected: open Social, turn off Spotify, Enter; space on a partly-on module
  turns on the rest; left closes; `a` is everything, then nothing; `q` prints nothing.
- [ ] **Step 2:** They fail.
- [ ] **Step 3:** Rows are the modules and the open one's parts, redrawn with the screen cleared below them.
- [ ] **Step 4:** They pass, and the list looks right in a real terminal of 80 by 24. Commit.

### Task 4: The window

**Files:** Modify `modules_json` (adds `parent`, null for a module), `modules.js`, `updater.js`. Test `tests/gnome_state.js`.

- [ ] **Step 1: Tests.** `toggle` on a part brings its module and needs; the last part off takes the module and what needs it; a
  module on brings all its parts; `summary(module, modules, on)` is `Only Discord` when partly on and the module's own
  text otherwise; `changed` sees one part.
- [ ] **Step 2:** They fail.
- [ ] **Step 3:** `Adw.ExpanderRow` with a `Gtk.Switch` for a module with parts, an `Adw.SwitchRow` for each part.
- [ ] **Step 4:** They pass, and the window is opened and looked at. Commit.

### Task 5: Documents

- [ ] README's Modules section, `docs/reference.md`, `CHANGELOG.md`, and a line in the modules design that its non-goal is
  replaced. Commit: `docs(modules): picking inside a module`.
