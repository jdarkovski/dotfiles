---
name: godot-workflow
description: Use for any work in a Godot project on this machine (setting a project up, writing GDScript, building scenes, running, testing or play-testing the game, multiplayer tests), before touching code. Says how to set a project up with godot-project, run the game silently with godot-run, check it with godot-check, and work with the Godot MCP toolkit, the GDScript language server and the format hook. GodotPrompter's skills say how to build each system; this one says how to work here.
---

# Godot on this machine

These dotfiles installed Godot (Fedora's package, or Godot.app on macOS), the Godot MCP toolkit
(Claude's `godot-mcp-toolkit` server, and its editor plugin in each project's `addons/`), GodotPrompter
and this plugin: GDScript code intelligence, a hook after every edit, and the commands below in
`~/.local/bin`.

## Rules

- **A project's own `CLAUDE.md` comes first.** Where it has its own run, import or test scripts (a
  `tools/dev/` folder, say), use those; the commands here are for projects without them.
- **Never run `godot` yourself to play or test the game.** Use `godot-run`: no window on the desktop,
  no sound, a time limit, a log, its own `user://`. A window or sound is the user's call: pass
  `--visible` only when they ask to see the game.
- **Before building a system, load the matching `godot-prompter:*` skill**, and agree the design with
  the user for anything bigger than a small fix.
- **Before calling work done**, `godot-check` passes and you have seen it run: a `godot-run` log, a
  screenshot, a test.
- Commit the `.uid` files Godot writes beside scripts and resources.

## Setting a project up

`godot-project <path>` sets up the project at path, or here; given an empty or missing folder (or
one holding only a new repository's `.git`), it makes a new project there first (`--name`,
`--renderer forward_plus|mobile|gl_compatibility`). It adds git, Godot's ignores, the MCP toolkit's
plugin (turned on) and a starter `CLAUDE.md`. Run it in an existing project too, before working in
it. `godot-toolkit` alone updates the toolkit's plugin.

Start Claude in the project's folder (or the folder holding it as `./game`): the language server, the
MCP server and the commands all find the project from there.

## Writing code

- Write GDScript with the file tools, typed (`var speed: float`, `func move(delta: float) -> void`).
- After each edit to a `.gd` file outside `addons/`, the hook:
  - formats it with `gdscript-formatter`, but only when it was in that style before the edit, or is
    new. Then it tells you to read the file again before editing it further;
  - parses it with Godot. A parse error comes back as a hook error: fix it before going on. A new
    `class_name` is handled for you (the hook refreshes Godot's class cache);
  - passes on `gdscript-formatter lint`'s findings for a formatted file, as context, not errors.
  A project that formats with gdtoolkit (`gdformatrc`) keeps its own tools. `GDSCRIPT_FORMAT=off`, in
  the project's `.claude/settings.json` `env`, turns formatting and lint off; the parse check stays.
- Code intelligence (the LSP tool: definition, references, hover, symbols, diagnostics on `.gd`
  files) comes from Godot's own language server:
  - from the Godot editor, when it has this project open;
  - else, in a project without the MCP toolkit, from a headless editor started for it;
  - else from nothing, as a second editor on a project with the toolkit would break the toolkit's
    hold on the real one. The hook's parse check still catches errors. Once the user opens the
    project in Godot, it connects within about 15 seconds.

## Scenes and resources

- With the editor open and the MCP toolkit on, change scenes through its tools
  (`scene_create_node`, `node_set_property`, `editor_save_scene` and the rest), not by editing
  `.tscn` files under the editor, which would overwrite them.
- With the editor closed, editing `.tscn`/`.tres` text is fine. Keep `ext_resource` ids and uids
  consistent, then run `godot-check`, whose import step tells you what Godot thinks of them.

## Running the game: godot-run

```bash
godot-run -t 20                       # the main scene for 20 seconds, rendered out of sight
godot-run res://levels/test.tscn -t 10 --headless   # no rendering at all: fastest
godot-run -n 3 -t 40 -- --autotest=join             # 3 copies at once, for multiplayer
```

- A run ends after `-t` seconds (30 by default), or when the game quits. PASS or FAIL comes from the
  exit status and the log: script errors, parse errors and crashes fail it.
- Logs: `<project>/.godot/godot-run/<tag>[-<i>].log`. Each copy's `user://` is
  `<project>/.godot/godot-run/data/<tag>[-<i>]/godot/app_userdata/<project name>/`, so a run never
  touches the real save.
- Several copies (`-n`): each gets `--copy=<i> --copies=<N>` after your game arguments, i counting
  from 0, in `OS.get_cmdline_user_args()`. Copy 0 starts first: make it the host. Write the game's
  test modes to read these, act, print what happened and `get_tree().quit(<status>)`.
- Rendering out of sight needs gamescope (Linux). Without it (macOS), runs are `--headless`.
- To see a frame, have the game save one under a test argument
  (`get_viewport().get_texture().get_image().save_png("user://shot.png")`), then read the PNG from
  the run's `user://`. Show it to the user.
- With the editor open, the MCP toolkit can also run the game for you (`game_start`,
  `runtime_screenshot`, `input_simulate`, `game_stop`). That game is visible on the desktop, so use it
  when the user is watching.

## Checking: godot-check

`godot-check` runs the project's own `tools/check` when it has one (`--generic` skips it).
Otherwise: a headless import, every script outside `addons/` compiled, the main scene booted
(`--no-boot` skips it), and the GUT or gdUnit4 tests, where a GUT run in which no test ran fails.
Style is reported but doesn't fail. Fix every failure, and every warning in your own code.

## The Godot MCP toolkit

- Its tools need the editor open on the project, with the plugin on (`godot-project` turns it on).
  Opening the editor (`godot -e --path <project>`) puts a window on the desktop: ask the user first,
  or ask them to open it.
- Read logs with `source: "buffer"`.
- The server and the plugin are pinned to the same release (`GODOT_MCP_VERSION` in
  `~/dotfiles/shared/godot.sh`). If the server complains about the plugin's version, run
  `godot-toolkit` in the project.
