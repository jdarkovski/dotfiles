# Reference

Everything these dotfiles set up, and where to change it. The [README](../README.md) has the short version.

## What install asks

The line in the README runs `get.sh`, which installs git (with Homebrew on a Mac, and with gh on Fedora),
downloads the dotfiles to `~/dotfiles` and runs `install.sh`. If `~/dotfiles` is a copy already it's updated, and
if it's anything else `get.sh` stops.

On Fedora and macOS, install asks which [modules](#modules) you want, the computer's name and your sudo
password, and offers to sign you in to GitHub. The rest comes from that sign-in:

- git's name and email, from your GitHub profile (the no-reply address if your email is private)
- an SSH key, added to GitHub for login and commit signing
- Claude's GitHub MCP server, signed in through `gh`

It ends with a list of what's left, such as logging out and back in and signing in to Claude,
Copilot, Spotify and Vesktop. Running it again only does what's missing.

On macOS, sign in to the App Store before you start, and Xcode installs in the same run; otherwise
it's on the list of what's left, and running install again once you've signed in finishes it.

On Ubuntu Server, install asks for nothing but your sudo password, where sudo wants one, and signs in
to nothing: git can clone and pull, and has no name or key to commit with.

## Commands

| Command | Does |
| --- | --- |
| `dot install` | Sets everything up |
| `dot update` | Pulls the repo, then updates packages and apps, toolchains, Neovim, VSCodium, the Unity CLI and Claude Code. On Fedora it takes a snapshot of `/` first, and updates Flatpaks, LM Studio and Proton-GE too; on macOS, Homebrew's formulae and casks and the App Store's apps; on Ubuntu Server, apt's packages and the tools that came from their own releases, and it says when Ubuntu wants a restart but never restarts the computer, though services an upgrade touches are restarted. Your settings stay as you left them |
| `dot modules` | Opens the list of modules to turn on and off. `dot modules on <module>` and `dot modules off <module>` change one, or one app of it, as in `dot modules on social/discord`, and `dot modules list` shows which are on |
| `dot uninstall` | Removes the links and restores the `.bak` files they replaced, gives Godot and Unity their own script editors back, and on macOS stops the bar and brings Apple's menu bar back |

## Modules

`shared/modules.txt` names the modules, what each needs and what it's described as. Each computer keeps its
own choice in `~/.config/dotfiles/modules`, and `dot install` and `dot update` skip what's off. With no such
file, as on a computer set up before there were modules, every module is on. Ubuntu Server has none.

A module made of several apps has parts, with ids such as `social/discord`. The window on Fedora and the list in the
terminal begin with the modules, with an icon or a dot for each app that's lit while it's on, and each opens a page to
pick its apps on. Extras has the modules that are one thing: Desktop look, Claude Code, Local AI and Rattle. A module is
on while any of its parts is. The choice is saved as `social` when all of it is on, so an app added to it later comes too, and
otherwise as the parts you picked, so a new one stays off.

Rattle is the exception: it's on only where you pick it. Turning it on gets its repo at a fixed commit, in
`~/.local/share/claude-skills/rattle`, gives Claude its `rattle` and `antt` skills and a guide to this setup, and
builds AnTT, its proof checker (`antt`). The compiler (`rattle`) is built by `rattle-build`, when you run it: four
to six hours on 12 cores, with 32 GB of memory. `dot update` never builds either. It's a research preview that only
runs on x86-64 Linux, and its makers say not to use it in production.

In any list, a line that ends in `@claude` belongs to that module, and one in `@social/discord` to that part. A
module that has parts is tagged by them, never by itself. A line with two tags is there while either is on, as
GameMode is for Steam and Lutris, and one with `@!programming/languages` is there while Languages is off. A line
with no tag is always there.

Turning a module off uninstalls what these dotfiles installed for it, noted in
`~/.local/state/dotfiles/installed`. What you had already, what another module wants and what something else
you installed needs all stay. On a computer set up before there were modules there's no note, so any app in
the lists counts; the list it shows before it asks is the place to check. A change that stops halfway, with the
network gone say, is carried on with the next time you run `dot modules` or press Apply.

Left behind are the package sources, Xcode, the 32-bit video drivers, `~/.cargo` without its toolchain,
Proton-GE, gdscript-formatter and Blender's MCP add-ons.

## What you get

| Area | |
| --- | --- |
| System, on Fedora | RPM Fusion, full multimedia codecs, COPRs, VSCodium's repo, snapper snapshots of `/`; LibreOffice, Fedora Media Writer, Ptyxis and unused GNOME apps (Calculator, Calendar, Camera, Characters, Clocks, Parental Controls and more) removed |
| System, on macOS | Homebrew, installed if it's missing, and its formulae and casks; Xcode from the App Store, with its licence accepted and its first launch run; GarageBand, iMovie, Keynote, Numbers and Pages removed; Touch ID for sudo, inside tmux too; the firewall on; no analytics sent to Apple; `wget` and Podman, which Fedora ships, with Podman's Linux VM made for it (`podman machine start` runs it) |
| Apps | Firefox, hardened: uBlock Origin, with lists for tracking links and cookie banners too, strict tracking protection, HTTPS-only mode, encrypted DNS, DuckDuckGo as the search engine, and no search suggestions, password manager, notification or location prompts, ads, telemetry, experiments or AI features; Firefox Home in place of Fedora's start page, the last session restored, and no Fedora bookmarks. Then Steam, Vesktop, Godot, Unity Hub, VSCodium, Blender, Spotify, OBS Studio, HandBrake, Blockbench, Obsidian, Prism Launcher, Heroic Games Launcher, Chromium, EasyEffects, Mission Center, ArtCraft Launcher, JetBrains Mono Nerd Font. On macOS, the same from Homebrew's casks, with ungoogled-chromium as Chromium, without EasyEffects, Mission Center and ArtCraft Launcher, with Steam as the client alone, for testing a game's Steamworks, and with Firefox as the default browser |
| GNOME, on Fedora | Super+Enter opens Ghostty, Ctrl+Alt+Del Mission Center, Ctrl+Shift+Esc btop, JetBrains Mono as the monospace font, dark style, slate accent, macOS-style red, yellow and green window buttons on the left, no hot corners, flat mouse, no auto-suspend, Performance mode, VRR, the app grid on one page, Settings then Internet, Media, Create, Development, Games and System folders, which new apps join by category; Dash to Dock, Blur my Shell, Caffeine, AppIndicator, Coverflow Alt-Tab, Activate Window By Title; and these dotfiles' own icon in the top bar, with how many updates wait for the dotfiles, Fedora's packages and the Flatpaks, the dotfiles' version, and a button that runs `dot update` in a window, which asks for your password, shows each step and how it ended, and can be closed while the update carries on |
| macOS's settings | Dark mode with the Graphite accent; a Dock that hides, at 48px, with no recent apps, holding Firefox, Steam, Vesktop, Godot, VSCodium, Ghostty, Blender and Spotify; no hot corners; Finder in list view with the path bar, status bar, hidden files and every extension showing, folders first; the fastest key repeat, held keys repeating, and nothing you type changed for you; tap to click, no mouse acceleration; screenshots in `~/Pictures/Screenshots`; save dialogs opened in full; High Power mode and an always-on display on the charger |
| Bar, on macOS | A [sketchybar](https://github.com/FelixKratz/SketchyBar) bar in place of Apple's menu bar, which hides until the pointer reaches the top of the screen: pills like tmux's and the prompt's, in their colours, on a bar with nothing behind it, with Pro Black as the wallpaper. Workspaces, the current one filled and empty ones dimmed, and the front app on the left; the time, the date, the battery (red at a fifth or less, green on the charger), memory in use and how busy the processors are (each red from nine tenths up) on the right; and, only while they have something to say, what Spotify is playing, muted sound, a missing network and a disk that's nine tenths full. Nothing on it can be clicked and it mirrors no menu-bar icon, which keeps it clear of sketchybar's open bugs on macOS 27. sketchybar comes from its author's Homebrew tap, the one tap added, with only that formula trusted |
| Gaming, on Fedora | Steam games named in GNOME, FSR4 on RDNA 4, Proton-GE as Steam's default, Steam's performance monitor in full detail at the top left, no GPU rendering in Steam's web views, GameMode, Gamescope, ProtonTricks, Lutris |
| On Ubuntu Server | zsh as the login shell, with the prompt, plugins, aliases and history search the other two have: Starship, atuin, zoxide, fzf, eza, bat, fd, ripgrep and btop; tmux with sesh; git with delta and lazygit; Neovim; `dot`; and Ghostty's terminal description, in `/etc/terminfo`, so tmux, Neovim and anything run with sudo work over SSH from Ghostty. Each tool is Ubuntu's own package where that's new enough, as all but sesh and tree-sitter are on 26.04, and otherwise the project's latest release, in `~/.local/opt`, checked against the checksum GitHub publishes for it; no PPA, snap or other package source is added. Neovim is the same AstroNvim config with the packs for Lua, shell, JSON, YAML, TOML and Markdown, and without Copilot, claudecode.nvim, Discord presence, the test runner and the other languages' packs. Shell, JSON and YAML get highlighting, and shell gets shellcheck and shfmt, but no completion from a language server, as theirs need Node; on ARM, selene, a Lua linter, has no build and is left out. No toolchains, apps or Claude Code, no computer name set, and nothing about what the server is for or how it's locked down |
| Shell | zsh, Starship, atuin, zoxide, fzf, eza, bat, fd, ripgrep, fastfetch, duf, hyperfine, Ghostty, tmux with sesh and pills, lazygit. On macOS, Ghostty takes Option as Alt and blurs its background, Ctrl+Cmd+Enter opens a new Ghostty window from any app while Ghostty is running, as Super+Enter does on Fedora, and apps started from the Dock find the shell's tools |
| Git | delta, SSH-signed commits, the newest branches and tags listed first, rebases that stash your changes, squash fixups and move stacked branches, the diff under the commit message as you write it, a prompt when a command is mistyped, Git LFS, HTTPS logins (GitLab's, say) in GNOME's keyring or macOS's Keychain, and GitHub's through `gh` alone |
| Toolchains | mise (Node, Bun, Go, Java, Kotlin, Zig), rustup, uv, .NET 10, GCC, or Apple's clang on macOS, CMake |
| Neovim | AstroNvim v6, 18 language packs, Copilot, claudecode.nvim, Discord presence. On an Apple Silicon Mac, where Mason has only an Intel debugger for C#, it debugs C# with a copy of the one VSCodium's C# extension brings |
| VSCodium | Kanagawa Dragon, JetBrains Mono, 20 extensions from Open VSX, Unity's snippets, CMake Tools and CodeLLDB, for debugging C and C++, among them, and the Vim extension with AstroNvim's keys: Space as the leader (`Space w` saves, `Space e` the explorer, `Space ff` finds files, `Space fw` words, `Space la` code actions, and the rest of its buffer, LSP, git and debugger keys), `jj` or `jk` to leave insert mode, Ctrl+H/J/K/L between splits, the explorer's `a`, `r`, `d`, `h` and `l` as in Neo-tree, the system clipboard, relative line numbers |
| Godot | On Fedora, the Godot project's own newest stable release, in `~/.local/bin/godot`, checked against the checksum GitHub publishes, with its launcher and project file type, as Fedora's package falls behind; `dot update` moves it on to each new release, and a new release starts from the last one's editor settings. Neovim as the external editor, scripts changed on disk reloaded without asking, `gdscript-formatter` on save; `godot-project` sets a project up for Claude (git, Godot's ignores, the MCP toolkit's plugin turned on, a starter `CLAUDE.md`), `godot-run` runs a game silently and out of sight with its own `user://` (several copies at once for multiplayer), `godot-check` checks a project (import, every script compiled, a boot, the GUT or gdUnit4 tests), and `godot-toolkit` updates a project's MCP plugin. Written for Linux and macOS |
| Unity | Unity Hub from Unity's dnf repo, opening its terminal in Ghostty; the Unity CLI with no usage analytics, crash reports, plugin tips or update check; Neovim, in Ghostty, as Unity's script editor, brought forward by Activate Window By Title; `unity-project [path]` adds Unity's Pipeline package, for the CLI and Claude, and the Neovim IDE package, which writes the `.sln` for its C# server, and puts the project on Vulkan. On macOS, Unity Hub comes from Homebrew and Unity's script editor is VSCodium, as the Neovim package doesn't support macOS yet; Unity reaches it through a link with "code" in its path, which is what makes Unity write the project files C# completion reads |
| Unreal Engine | Epic has the engine behind a sign-in, so you download the Linux zip from [unrealengine.com/linux](https://www.unrealengine.com/linux) (20 to 30 GB, and more unpacked), and `unreal-install` unpacks it into `~/.local/opt`, puts it among the apps and opens `.uproject` files in it. On macOS the Epic Games Launcher installs it. `unreal-project [path]` sets up a project, on 5.8 or newer: Epic's MCP server on, starting with the editor and sending no usage reports, Claude told where it is, 31 C++ skills ([quodsoler/unreal-engine-skills](https://github.com/quodsoler/unreal-engine-skills), at a fixed commit) in that project alone, and the list of its C++ that completion in VSCodium and Neovim reads. On Fedora, Unreal opens C++ in VSCodium, which comes with it: Unreal looks for VS Code by its command, `code`, and opens no C++ project without it, so `code` runs VSCodium (or VS Code itself, where you have it). `unreal-project` makes the workspace Unreal opens there, set to debug with CodeLLDB, as Microsoft's debugger isn't let into VSCodium, with Unreal's own types readable and C++ left in its own style as you save. The server can run any Python in the editor, so none of its tools are allowed ahead of time: Claude asks, unless you tell it not to. Turning Unreal off leaves the engine and your projects |
| LLMs | LM Studio in the Development folder, `lms` on the PATH, Developer Mode and its resource monitor, and no models downloaded; on AMD GPUs, Fedora's ROCm, and LM Studio's ROCm engine beside its default Vulkan one. On macOS, LM Studio from Homebrew's cask, with the same settings |
| Claude Code | Settings (compacting at about 467k tokens, Alt+S for Send now, no error reports or surveys, no session links in commits or pull requests), plugins, Epic's for Unreal Engine among them, the `unity-workflow` and `unreal-workflow` skills, the cc-blender-skill pack of 30 Blender skills, language servers, and MCP servers for GitHub, Godot (on the release its editor plugin is on, its tools allowed), Unity, Bevy, Blender (the community MCP for Blender and Blender Lab's official one), Playwright, on the Chromium these dotfiles install, and REA; and these dotfiles' own plugins, in `claude/`: `godot`, with GDScript code intelligence from Godot's own language server, `gdscript-formatter` and Godot's parse check after each of Claude's edits, and a `godot-workflow` skill; and `repo`, for professional repositories: `/repo:new` sets one up (the stack's start, git hooks and `tools/check` that hold its rules, the documents, and after one yes the GitHub repository and its settings), `/repo:adopt` brings an existing one in, `/repo:work` and `/repo:release` keep it on its rules (feature branches, conventional commits, a hand-written changelog, semver releases), and a guard keeps session links out of commits and pull requests |

`home/claude/.claude/CLAUDE.md` is my own, and is linked only where gh is signed in as the owner of the repo the
dotfiles came from; in a fork, replace it with yours.

## Changing things

Edit a list, then run `dot install`.

| Add or remove | File |
| --- | --- |
| Module, or a part of one | `shared/modules.txt`, then its tag in the other lists |
| Config files that belong to a module | `shared/home-modules.txt` |
| Package, on Fedora | `fedora/packages.txt` |
| COPR | `fedora/copr.txt` |
| App from its own releases page | `fedora/releases.txt` or `macos/releases.txt` |
| ROCm package, on AMD GPUs | `fedora/rocm.txt` |
| Flatpak | `fedora/flatpaks.txt` |
| App to remove, on Fedora | `fedora/remove.txt` |
| GNOME setting | `fedora/gsettings.txt` |
| GNOME extension | `fedora/extensions.txt` |
| The top bar's updates icon and its update window, on Fedora | `fedora/home/gnome/`; the window's steps and their names are `UPDATE_STEPS` in `fedora/steps.sh`. GNOME leaves it off on a release its `metadata.json` doesn't name: after moving to a new Fedora, add the GNOME version to `shell-version`, log out and in, and see that it works |
| Drive that isn't mounted or shown | `fedora/hidden-drives.rules` |
| App that install and update offer to close | `shared/open-apps.sh` |
| App grid folder or order | `fedora/app-folders.txt` |
| The app that opens a type of file | `fedora/home/gnome/.local/share/applications/mimeapps.list`, or on macOS `macos/file-types.txt`, the ones Neovim opens |
| Keyboard shortcut, on Fedora | `fedora/shortcuts.txt` |
| Homebrew formula | `macos/formulae.txt` |
| Homebrew cask | `macos/casks.txt` |
| Homebrew tap, and the one formula trusted from it | `macos/taps.txt` |
| The bar's items, colours and plugins | `macos/home/sketchybar/.config/sketchybar/` |
| App Store app | `macos/appstore.txt` |
| Apple app to remove | `macos/remove.txt` |
| macOS setting | `macos/defaults.txt` |
| Dock app | `macos/dock.txt` |
| Power setting, on macOS | `macos/power.txt` |
| Package, on Ubuntu Server | `ubuntu/packages.txt` |
| Tool from apt or its own release, on Ubuntu Server | `ubuntu/tools.txt` |
| Shared config a server links | `ubuntu/home.txt` |
| Firefox policy | `shared/firefox-policies.json` |
| VSCodium setting | `shared/vscodium-settings.json` |
| VSCodium extension | `shared/vscodium-extensions.txt` |
| VSCodium key | `shared/vscodium-settings.json` for Vim's, in the editor; `shared/vscodium-keybindings.json` for the explorer, terminal and panels |
| Claude plugin | `shared/claude-plugins.txt` |
| Claude plugin of these dotfiles' own | `claude/`, listed in `claude/.claude-plugin/marketplace.json` (Claude reads it in place) |
| Claude skill pack, and the commit Rattle is built at | `shared/claude-skills.txt` |
| The commit of the Unreal skills | `UNREAL_SKILLS` in `shared/unreal.sh` |
| Claude MCP server's module | `shared/claude-servers.txt` |
| Claude setting | `shared/claude-settings.json` |
| LM Studio setting | `shared/lmstudio-settings.json` |
| Config file | `home/<app>/`, laid out as in `~`; `fedora/home/<app>/`, `macos/home/<app>/` or `ubuntu/home/<app>/` for one that only that OS links |
| Godot MCP toolkit release | `GODOT_MCP_VERSION` in `shared/godot.sh` (`dot update` says when a newer one is out); then `godot-toolkit` in each project |

## Theme

Kanagawa Dragon, set in Ghostty, the Starship palette (tmux's status bar uses it too), Neovim
(`lua/plugins/kanagawa.lua`) and VSCodium. Everything else uses the terminal's colours, except
Fedora's window buttons, which use macOS's red, yellow and green (`fedora/home/gtk/`).

The wallpaper in the README's pictures is Curvy, from GNOME's own backgrounds (CC BY-SA 3.0).

## Tests

`tests/run.sh` runs the steps in a temp home folder, with stand-ins for the system's commands, so it
changes nothing on the machine it runs on.

`tests/container.sh [image]` is a real install: with Podman, as a user with sudo in a fresh Ubuntu
container (`ubuntu:24.04` unless you name another; `--arch amd64` for Intel), it installs twice,
starts a login zsh and Neovim, updates and uninstalls. It needs the network and takes a few minutes,
so `run.sh` leaves it out.
