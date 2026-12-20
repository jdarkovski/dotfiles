# Modules: design

Date: 2026-12-19. Status: approved by the owner in conversation ("awesome"), with one addition: the visual
changes are a module too, so they can be left out.

## Intent

A first-time user gets everything today: Steam, Unity, 18 languages and local AI, when they may have wanted
a nice terminal. They should pick what they want at install, and change it later, from the terminal or from
the icon in GNOME's top bar.

## Goals

- Install opens with a list of modules to turn on and off. Essentials is always on.
- A module turns on what it needs. Turning that off takes the module with it, and says so.
- An item two modules share stays while either is on.
- `dot modules` changes the choice later, on Fedora and macOS. On Fedora the icon's menu opens a window of
  switches, with the update window's progress pages.
- Turning a module off shows what goes, asks, and then uninstalls it.
- Each computer keeps its own choice. `dot install` and `dot update` skip what's off.
- A computer set up before modules has every module on, and nothing on it changes.

## The modules

| Module | Has | Needs |
| --- | --- | --- |
| Essentials (always on) | Terminal and shell, git, Neovim, Firefox, codecs, snapshots, shortcuts | |
| Desktop look | Dock, blur, dark style, window buttons, app folders; on macOS the bar, the Dock and dark mode | |
| Programming | Languages, VSCodium, Chromium, .NET, CMake, Neovim's language packs | |
| Game dev | Godot, Unity, Blender, Blockbench | Programming |
| Gaming | Steam, Proton-GE, Lutris, Heroic, Prism Launcher | |
| Creative | Blender, OBS Studio, HandBrake, EasyEffects, ArtCraft Launcher | |
| Claude Code | The CLI, its plugins, servers and skills | Programming |
| Local AI | LM Studio, and ROCm on an AMD GPU | |
| Social | Vesktop, Spotify, Obsidian | |
| Rattle (added 2026-12-20; Fedora only, off unless picked) | Rattle's repo, its skills for Claude, AnTT, and `rattle-build` for the compiler | Claude Code |

In the first pick only Desktop look is on, as it's what the README shows. With no terminal to ask on,
everything is on, as it was before modules.

## Non-goals

- Picking single apps within a module; the lists are there for that. (Since replaced:
  [picking inside a module](2026-12-20-module-parts-design.md).)
- Ubuntu Server, which has the essentials alone.
- A window on macOS.

## Anti-goals

- Uninstalling something you installed yourself, or that something else needs.
- Deleting saves, projects, models, an app's settings, or anything else you made.

## Approaches

1. **Tags in the lists** (chosen). `blender @game-dev @creative`: one line an item, in the file it's in now,
   read by the one function that reads every list. An untagged item is an essential.
2. **A folder for each module**, each with its own lists. Tidy, but a shared item would be in two places and
   every path in the repo would move.
3. **Ansible or Nix.** Has all this, and would replace everything else that works.

## How it works

- `shared/modules.txt` names the modules. `~/.config/dotfiles/modules` has the ones that are on here; with no
  such file, all are.
- `list` leaves out an item whose modules are all off. `list_off` gives only those. `@!programming` is for
  when Programming is off, as Neovim's light setup is.
- Steps that belong to a module run while it's on.
- What install puts in is noted in `~/.local/state/dotfiles/installed`, and only what's noted is removed. On a
  computer set up before modules there's no note, so every listed app found there counts as installed by the
  dotfiles. The list shown first is where you'd see one that isn't.
- A system package goes only if nothing you installed, and nothing in the lists, needs it; with no answer from
  dnf or Homebrew, it stays. The list shown has only what really goes. First, dnf is told that the packages in
  the lists are wanted, or its own clean-up could take one that came as another's dependency.
- `~/.local/state/dotfiles/unfinished` has the modules of a change that was cut short, so the next one carries
  on with it.
- Desktop look off sets each of its settings that's still as install set it back to GNOME's or macOS's own.
- The window asks `dot modules plan` what a choice would do, and runs `dot modules set`.

## Left behind

Xcode (too big to fetch again by mistake, and macOS's tools may point at it), repos, the 32-bit video
drivers, `~/.cargo` without its toolchain, Proton-GE, gdscript-formatter and Blender's MCP add-ons. The end says what's left where it matters.
