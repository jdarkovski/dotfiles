# Picking inside a module: design

Date: 2026-12-20. Status: approved by the owner in conversation ("continue"). It replaces the non-goal "Picking
single apps within a module" of [modules](2026-12-19-modules-design.md).

## Intent

Someone who wants Discord and not Spotify should get only Discord, without editing a list. Unreal Engine, which comes
next, is big and not for everyone, so Game dev needs this first.

## Goals

- A module made of several apps opens, and each app in it has a switch of its own: in the terminal's list, in the
  window on Fedora, and as `dot modules on social/discord`.
- An app brings its own extras: with Unity off, its Claude plugin and server and its editor add-ons stay out too.
- Nothing changes on a computer that's set up, until you pick.

## Non-goals

- Parts of Desktop look, Claude Code, Local AI or Rattle, each of which is one thing.
- Single languages within Languages.
- A window on macOS.

## Anti-goals

- Those of modules: never uninstall what you installed yourself or something else needs, nor delete what you made.
- A long flat list.

## The parts

| Module | Parts | Needs |
| --- | --- | --- |
| Programming | Languages, VSCodium, Chromium | |
| Game dev | Godot, Unity, Bevy, Blockbench; then Unreal | Languages |
| Gaming | Steam, with Proton and its tools; Lutris (Fedora), Heroic, Prism Launcher | |
| Creative | Blender, OBS Studio, HandBrake, EasyEffects (Fedora), ArtCraft | |
| Social | Discord (Vesktop), Spotify, Obsidian | |

Claude Code needs Languages too, and no longer VSCodium or Chromium.

## Approaches

1. **Parts as small modules inside their parent** (chosen). `social/discord` is an id like any other, so the lists'
   tags, what needs what, uninstalling and a change that was cut short all work as they do.
2. **A list of apps to leave out.** Less to change, but it can't say what needs what, or what an app brings along.
3. **Some 20 modules and no parents.** Nothing new to build, and a list nobody wants to read.

## How it works

- `shared/modules.txt` has a line for each part, under its module: `social/discord|Discord||Vesktop|Vesktop`. One
  with nothing to say for an OS isn't offered on it.
- A module is on while any of its parts is. A part turns its module on, and the last part off turns it off.
- `~/.config/dotfiles/modules` has `social` when all of it is on, and `social/discord` when only that is. So a part
  added later arrives where the whole module is on, and stays off where you picked only some. A file from before
  parts has whole modules, and means what it did.
- Tags name parts: `md.obsidian.Obsidian @social/obsidian`. An app is in one module alone, so Blender
  is Creative's and no longer Game dev's too (owner, 2026-12-20). A package two apps use has both tags.
- The window and the terminal both begin with a short page: a row for each module, with its apps' icons, or dots, lit
  where they're on, and one for Extras, which has the modules without parts. Each row opens a page with its apps. (The
  first try, one long list that opened in place, was "really ugly".)
- What a change would do is said beside Apply, and why something came along.

## Left to the builder

The words, the keys beyond those, and the order of work.
