---
name: unreal-workflow
description: Use for any work in an Unreal Engine project or on a game made with Unreal on this machine (a .uproject, Unreal C++, Blueprints, levels, play-testing, builds), before Epic's unreal-mcp skill or the ue- skills act. Says which engine to use, how to set a project up with unreal-project, how to split work between C++ and Blueprints, and how to build, check and package the game from here.
---

# Unreal Engine on this machine

These dotfiles set up Epic's Claude plugin (`unreal-mcp`: driving the open editor), and in each Unreal project 31 C++
skills (`ue-…`: how to write each system). This skill says how to work here. Where they disagree, this one wins.

## Before anything

1. The engine: on Fedora `~/.local/opt/UnrealEngine`, on macOS `/Users/Shared/Epic Games/UE_<version>`. `ENGINE` below.
   Missing? Ask the user to get it: `dot install` says how. Epic has it behind a sign-in, so you can't.
2. Run **`unreal-project`** in the project, with the editor closed, if `.mcp.json` has no `unreal-mcp` (or
   Epic's `unreal-mcp-proxy`) or the `ue-`
   skills aren't there. Then Claude has to be started again in the project's folder to see them. Run it again after
   adding a class or a module, so the list C++ completion reads is up to date.
3. On Fedora, C++ opens in VSCodium: Unreal looks for a `code` command, and `~/.local/bin/code` runs VSCodium. "To open
   this project you must first install VS Code" means that command is missing: `dot update` links it. Don't install VS
   Code. `unreal-project` makes `<Project>.code-workspace`, and F5 in it debugs with CodeLLDB.
4. The `ue-` skills were checked against Unreal 5.8. Read the engine's version in `ENGINE/Engine/Build/Build.version`, and
   check an API in the engine's own headers (`ENGINE/Engine/Source`) when it's newer.
5. Git: a new project needs `git init -b main`, Git LFS for `*.uasset` and `*.umap` **before** the first commit, and
   `Binaries/`, `DerivedDataCache/`, `Intermediate/` and `Saved/` ignored.

## C++ or Blueprint

Logic, data types, components, saving and networking go in C++, where a change can be read, searched and compared.
Blueprints are children of those classes, for assets, looks, tuning values and level scripting. Expose what a Blueprint
needs with `UPROPERTY(EditDefaultsOnly)` and `BlueprintImplementableEvent`. If the project or the user does it another
way, follow them. `.uasset` and `.umap` files are binary: change them through the editor's server, never as files.

## The editor's server

- It's there only while the editor is open on this project. No tools? Ask the user to open the project, then check with a
  read-only call. Its first answers can take a while as shaders compile.
- **Commit before a run of edits**, and save through the server after it. An edit to an asset can't always be undone.
- `execute_tool_script` runs any Python in the editor, with your user's rights. Use a tool made for the job when there is
  one, keep scripts short, and say what one will change before you run it.
- One change at a time: calls that touch the same asset can overlap.

## Building C++

```sh
"$ENGINE/Engine/Build/BatchFiles/Linux/Build.sh" <Project>Editor Linux Development -project="<full path>.uproject"
```

(`Mac` for `Linux` on macOS.) Build with the editor closed after changing a header, a constructor or a `UPROPERTY`.
For a change inside a function with the editor open, use the server's Live Coding tool, if it has one on this system.
Fix every error and warning before going on, starting from the first.

## Checking it works

Before calling a feature done:

1. Build it, with no warnings from the project's own code.
2. Play it in the editor through the server, do what the feature is for, take a screenshot and look at it.
3. Read the output log for `Error` and `Warning` lines from the project, and fix them.
4. Run the project's automation tests, with the editor closed:

   ```sh
   "$ENGINE/Engine/Binaries/Linux/UnrealEditor-Cmd" "<full path>.uproject" -ExecCmds="Automation RunTests <Filter>; Quit" \
     -unattended -nullrhi -nosplash -log
   ```

   Its exit code alone isn't proof: look for the tests by name in the log.
5. Stop playing, save, and tell the user what you saw, with anything you couldn't check.

## A build for Linux

```sh
"$ENGINE/Engine/Build/BatchFiles/RunUAT.sh" BuildCookRun -project="<full path>.uproject" -platform=Linux \
  -clientconfig=Development -build -cook -stage -pak -archive -archivedirectory="<project>/Build/Linux"
```

`-clientconfig=Shipping` is for a release. It takes long and uses every core, so say so first, and run it in the
background. Start the result and look at it before saying it works.

## Not checked yet

These commands are Epic's own and long-standing, but these dotfiles were written before an engine was installed here.
When one is refused, read its help, use what works, and tell the user so this skill can be corrected.
