# Unreal Engine: design

Date: 2026-12-20. Status: approved by the owner in conversation ("do as you recommend!"). Built after picking
inside modules, as Unreal is then one of Game dev's parts.

## Intent

Unreal beside Godot and Unity in Game dev, with Claude able to build, check and package a game in it: one
command sets up a project, and the rest works as the other two do here.

## Goals

- `dot install` says where to get the engine. `unreal-install` unpacks it, adds Unreal to the apps and makes
  `.uproject` files open in it.
- `unreal-project` sets up a project for Claude and Neovim, and can be run again without harm.
- Claude has Epic's plugin, C++ skills in Unreal projects alone, and a guide to this machine.
- C++ for a game's logic, with Blueprints on top for looks and tuning. This is our pick; the owner left it to us.

## Non-goals

- Downloading the engine: Epic has it behind a login.
- Building the engine from source, some 225 GB.
- Ubuntu Server.

## Anti-goals

- Allowing Claude's editor actions ahead of time. Epic's `execute_tool_script` runs any Python in the editor, and
  with tool search on it comes through the same `call_tool` as everything else, so no rule can tell them apart.
- Deleting an engine or a project. Both stay when Game dev is turned off.
- Writing over a project's own `.mcp.json` entries or editor settings.

## What Epic has (checked 2026-12-20)

- Unreal 5.9 is the newest. The Linux build is a 20-30 GB zip from unrealengine.com/linux, behind an Epic login.
- The editor's MCP server came with 5.8 and is experimental: plugins `ModelContextProtocol` and `AllToolsets`, at
  `http://127.0.0.1:8000/mcp`, with no login of its own. Without `AllToolsets` it has no tools.
- `unreal-engine-skills-for-claude-code@claude-plugins-official` is Epic's Claude plugin, and supports Linux. It
  has no `.mcp.json`; each project gets its own.
- Epic lists VS Code and Rider as the code editors on Linux, not Neovim.

## Approaches

1. **Epic's server and plugin, with a project command** (chosen). It comes with the engine and covers the editor.
   It's experimental, so names may change with a release.
2. **A community server** (`db-lyon/ue-mcp`). Supports older engines, but it's a plugin to build into every
   project, for what Epic's does already.
3. **Skills alone.** Claude could write C++ and never see the editor, so it couldn't check its work.

## How it works

- **`unreal-install <zip>`** (Fedora) unpacks to `~/.local/opt/UnrealEngine-<version>`, checks for room first, links
  `~/.local/opt/UnrealEngine` to it, and writes the desktop entry and the `.uproject` type. With no zip given it looks
  in Downloads. An engine that's there already is left alone.
- **`unreal-project [path]`** finds the `.uproject` as `unity-project` finds its project, then:
  - enables the two plugins in the `.uproject`;
  - sets `bAutoStartServer=True` in the project's `EditorPerProjectUserSettings.ini`, as Epic's page and plugin
    disagree on the default, and turns `ModelContextProtocol.EnableAnalytics` off;
  - adds `unreal-mcp` to the project's `.mcp.json`, keeping what else is in it;
  - links the C++ skills into the project's `.claude/skills`, and lists the links in `.git/info/exclude`;
  - writes `compile_commands.json` for clangd with UnrealBuildTool's `GenerateClangDatabase` mode.
- **The C++ skills** are `quodsoler/unreal-engine-skills` (MIT, 31 skills), cloned at a fixed commit that's been read
  first. They aren't linked into `~/.claude/skills`: the list Claude gets is over its limit already, and some skills
  have lost their descriptions to that.
- **`unreal-workflow`**, a skill in this repo as `unity-workflow` is: which engine, setting up a project, building from
  the command line, play-testing through the server and looking at the result, saving and committing before a long
  run of edits, and packaging for Linux.
- **macOS** gets the Epic Games Launcher's cask, which installs the engine, and the same `unreal-project`. It can't be
  tested on this machine, and the changelog says so.

## To find out with the engine here

- Whether Unreal can open code in Neovim. If not, it opens VSCodium, and Neovim still has completion.
- Whether 5.9 still puts menus in the wrong place on Wayland, as reported for 5.7. Only then does the desktop entry set
  `SDL_VIDEODRIVER=x11`.
- The flags for building, packaging and `GenerateClangDatabase` on 5.9, before the skill names them.

## Left to the builder

Messages, the order of steps, and how the tests stand in for the engine.
