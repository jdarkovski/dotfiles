# Changelog

All notable changes to this project are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project adheres to
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [2.2.0] - 2026-12-21

### Added

- On Fedora, Unreal opens C++ projects in VSCodium. It said "To open this project you must first install VS Code", as it
  looks for a `code` command and nothing else; `code` now runs VSCodium, or VS Code itself where you have it.
  `unreal-project` makes the workspace Unreal opens, set to debug with the debugger VSCodium can have, and VSCodium is
  turned on along with Unreal.
- VSCodium colours Unreal's shaders (`.usf`, `.ush`) and reads `.uproject` and `.uplugin` files as JSON.

### Fixed

- VSCodium's C and C++ debugger is there from the start. Open VSX has only a shell of it, which asked to download the rest.

## [2.1.0] - 2026-12-20

### Added

- Unreal Engine, in Game dev. Epic has it behind a sign-in, so you download it: `unreal-install` unpacks the Linux zip
  and puts it among your apps, and on macOS the Epic Games Launcher comes with it. `unreal-project` sets a project up
  for Claude and Neovim: Epic's own MCP server in the editor, 31 C++ skills in that project alone, and C++ completion.
  Claude also gets Epic's plugin and a guide to working here. It's written from Epic's documentation and tested without
  the engine, so the first real project may turn something up.

### Changed

- Claude has the `unity-workflow` skill only where Unity is on.

### Fixed

- Ctrl+C in the terminal's list of modules ends it. It went on behind the prompt, and took what you typed next.
- The terminal's list of modules fits a small terminal, such as a tmux pane, with the row you're on always in sight.

## [2.0.0] - 2026-12-20

**Before you update:** if Firefox has logins saved, export them from `about:logins` first. Its password manager is off
from this version, and they can't be reached while it is.

### Added

- Rattle, Anthropic's language for programs with machine-checked proofs, as a module on Fedora that's off unless
  you pick it. Claude gets its two skills and a guide to this setup, AnTT, its proof checker, is built when you
  turn it on, and `rattle-build` builds the compiler, which takes hours.
- One line in a terminal sets up a new computer, on Fedora, macOS and Ubuntu Server alike, with no fork and
  nothing to install first. The GitHub sign-in can be skipped.
- Modules, on Fedora and macOS: Desktop look, Programming, Game dev, Gaming, Creative, Claude Code, Local
  AI and Social. `dot install` asks which you want the first time, and the essentials (the terminal, git,
  Neovim, Firefox) are always there. Game dev and Claude Code turn on the languages, which they need.
  `dot modules` changes the choice later, as does Modules… in the top bar's menu on Fedora. Turning one
  off shows what it would uninstall and asks; it leaves your files, and anything these dotfiles didn't
  install. A computer that's already set up has them all on, so nothing changes there.
- Single apps inside a module: open Social and pick Discord without Spotify, in the window on Fedora, in the
  terminal's list, or with `dot modules on social/discord`. Both begin with a short page of modules, show each
  app as an icon or a dot that's lit while it's on, and say what a change would do before you apply it. Blender is
  in Creative alone now. An app brings its own extras, so without Unity its Claude
  plugin and server stay out too. An app added to a module later arrives only where you have the whole module.
- An icon in GNOME's top bar, on Fedora, with how many updates wait. Its menu has the dotfiles'
  version, whether they have an update, the Fedora packages and Flatpaks that do, Update now, Check
  again, and What's new, this changelog. It checks after login, every four hours and after each
  update, without a password, and keeps the last result while offline. `dot install` turns it on,
  from the next login.
- Update now opens a window that runs `dot update` with no terminal in sight: it asks for your
  password once and doesn't save it, names each step and how far along it is, and says what went
  wrong or what's left for you. Closed, it carries on, and a notification says how it ended. The
  computer doesn't sleep meanwhile. `dot update` in a terminal is as it was.
- `dot update` says when some of Neovim's plugins or language tools didn't update, and when one of the
  places Fedora's packages come from can't be reached, which both passed for success before.
- Chromium: Fedora's, and ungoogled-chromium on macOS, as Homebrew's own Chromium is disabled.
  Firefox stays the default browser. Claude's Playwright drives this Chromium, in place of a build of
  its own that a new Playwright release could leave missing until the next `dot update`.
- HandBrake, Blockbench, Obsidian, Prism Launcher and Heroic Games Launcher, on Fedora and macOS, and
  EasyEffects and Lutris on Fedora; fastfetch, duf and hyperfine for the terminal; FFmpeg on macOS.
- Files open in the right app: text, code, data and settings files in Neovim, web pages in Firefox,
  pictures, sound, video and PDFs in GNOME's viewers, some 440 types in all, so a newly installed app
  doesn't take one over. An app you pick yourself in Files wins. On macOS, text and code files open in
  Neovim, through a small Neovim app made in `~/Applications`; the rest stay with Apple's apps.
- The "Welcome Disk" of a Focusrite Scarlett is no longer mounted or shown in Files and the dock.
- The app grid has an Internet folder, and its folders take in new apps by their category.
- `dot install` and `dot update`, and the update window, offer to close the apps some steps skip while
  they're open: Steam, unless a game is running, Blender, Godot, Unity and LM Studio. They close as with
  their own close button, so they can ask you to save; nothing is forced, and you can leave them open. On
  Fedora, the end names the open apps, Firefox say, that still run the version from before.
- `dot update` says when the Godot MCP toolkit has a release newer than the one these dotfiles pin.
- Location services and automatic problem reports are off, and Coverflow Alt-Tab has a white
  background.
- Steam's "GPU accelerated rendering in web views" (Interface > Advanced) is off. Like Steam's other
  settings, it's set while Steam is closed.
- LM Studio, the newest release from lmstudio.ai, in `~/.local/opt/lm-studio`, with a launcher in
  the Development folder and `lms` on the PATH. It starts in Developer Mode, shows its resource
  monitor and moves deleted chats to the trash; `shared/lmstudio-settings.json` holds these, set
  while LM Studio is closed. `dot update` installs new releases, unless LM Studio has updated itself
  already. No models are downloaded.
- On AMD GPUs, Fedora's ROCm, for LLMs and other GPU compute, and LM Studio's ROCm engine beside its
  Vulkan one, which stays the default. `fedora/rocm.txt` lists the packages, and `dot update` keeps
  them current.
- Claude Code compacts a conversation at about 467,000 tokens, a 500,000-token window less room for
  its reply, instead of near Opus's full 1,000,000. Every call re-reads the conversation, so this
  uses about a third less of the plan.
- Claude Code sends no error reports, shows no session survey, and leaves out the Zoom, ZoomInfo and
  browser-use plugins that claude.ai syncs to it.
- Alt+S is Claude Code's Send now, as Ghostty keeps Ctrl+Enter for fullscreen.
- Claude Code runs shellcheck on each shell script it edits in this repo.
- Unity Hub, from Unity's dnf repo, in the Development folder. Its Unity CLI button opens Ghostty,
  as an `x-terminal-emulator` in `~/.local/bin` hands apps that look for one to the default
  terminal.
- The Unity CLI, from Unity's installer, in `~/.local/bin`, with Unity's usage analytics turned
  off (shared with the Hub, and checked again on each install and update), and no usage pings, crash
  reports, plugin tips or update check of its own; `dot update` updates it. No Unity Editor is
  installed: pick one in the Hub or with `unity install`.
- Claude Code's Unity MCP server (`unity mcp`, from the Unity CLI), and Unity's official plugin and
  Microsoft's docs plugin, for Unity and C#.
- `unity-project`, run in a Unity project or given its path, adds Unity's Pipeline package, which
  the CLI and Claude drive the Editor through, and the Neovim IDE package (`com.walcht.ide.neovim`,
  at a fixed commit), which opens scripts in Neovim and writes the `.sln` and `.csproj` files
  `csharp-ls` reads, and sets the project's Editor and Linux builds to Vulkan alone, in place of
  Unity's automatic OpenGL.
  A settings file it can't read leaves a todo to set Vulkan in the Editor.
- Unity opens scripts in Neovim, in Ghostty, with nothing to pick in its preferences: Neovim is its
  script editor, and the Neovim package opens it through `x-terminal-emulator`, as the package's
  own Ghostty command never starts. Both are set in Unity's preferences while Unity is closed,
  which install starts as an empty file before Unity's first run; an editor or terminal you chose
  yourself stays, and `dot uninstall` gives Unity its own script editor back. The Activate Window By
  Title extension, from extensions.gnome.org, lets the package bring Neovim forward.
- A `unity-workflow` skill for Claude, which it loads for any Unity work, before Unity's own: use
  the installed Editor, run `unity-project` in every project, check games in Play mode with the
  Editor kept ticking, simulated input and Game view captures, and build for Linux from the open
  Editor.
- The cc-blender-skill pack's 30 Blender skills for Claude (modelling, materials, lighting,
  rendering, animation, export, reference-to-3D), linked into `~/.claude/skills` from a clone at a
  fixed commit in `~/.local/share/claude-skills`. `shared/claude-skills.txt` lists skill packs, and
  a skill of your own by the same name stays. Fedora's OpenCV, NumPy, SciPy and Pillow for Python
  run the pack's image scripts.
- Blender Lab's official MCP add-on, from the Blender Lab extensions repo, on Blender 5.1 and newer:
  turned on and started with Blender, on port 9877 beside MCP for Blender's 9876, with Blender's
  online access on, which the add-on needs. Claude's `blender_official` server runs the matching
  release through `blender-lab-mcp`, which looks the release's commit up once, so the server starts
  offline too. `dot update` updates Blender's extensions, this add-on included, while Blender is
  closed, and an add-on turned off in Blender is turned back on.
- Install lists signing in to Unity and installing an Editor among what's left for you, until both
  are done.
- Unity Hub and VSCodium install on their own, so one of their repos being down leaves a todo
  instead of stopping the install, and Unity Hub's repo file is rewritten when it differs from the
  one here.
- Git keeps HTTPS passwords and tokens for hosts such as GitLab in GNOME's keyring, through
  `git-credential-libsecret`. GitHub and its gists sign in through `gh` alone, now set in the linked
  git config, so a token never lands in the keyring even before `gh auth setup-git` has run; Unity
  Hub's GitHub sign-in uses `gh`'s too.
- These dotfiles' own Claude Code plugin, `godot`, in `claude/`, a marketplace Claude reads in place:
  - GDScript code intelligence from Godot's own language server: the editor's, when it has the
    project open; for a project without the Godot MCP toolkit, a headless editor started for it,
    with its own `user://`; otherwise none, as a second editor would take the toolkit's registry
    entry from the real one. It moves to the editor within about 15 seconds of it opening the
    project.
  - A hook around Claude's edits to `.gd` files: `gdscript-formatter` formats a file that was in its
    style before the edit, or is new, so other files are never reformatted wholesale; Godot's parse
    check sends errors back to Claude, refreshing Godot's class cache first for a new `class_name`;
    lint findings go to Claude as context. Projects on gdtoolkit keep their own tools, and
    `GDSCRIPT_FORMAT=off` turns formatting off.
  - A `godot-workflow` skill: how to set up, run and check a Godot project on this machine.
- `godot-project [path]` sets a Godot project up for Claude, or makes a new one in an empty folder:
  git, Godot's `.gitignore`, `.gitattributes` and `.editorconfig`, the Godot MCP toolkit's plugin
  turned on, and a starter `CLAUDE.md`.
- `godot-run` runs a Godot project with no window on the desktop and no sound (through gamescope, or
  `--headless`), a time limit, a log per copy and its own `user://`, so the real save is never
  touched, and on Linux a memory cap; `-n` starts several copies at once for multiplayer tests. It
  fails on script errors and crashes.
- `godot-check` runs a project's own `tools/check`, or else a headless import, every script
  compiled, a boot of the main scene and the GUT or gdUnit4 tests, with style reported. A GUT run in
  which no test ran fails, as when a `.gutconfig.json` is left naming a test that has gone.
- Godot reloads scripts changed on disk, by Claude say, without asking.
- The global `CLAUDE.md` has a GodotPrompter section.
- These dotfiles' second Claude Code plugin, `repo`, in `claude/repo`, for professional repositories:
  - `/repo:new` sets a new repository up in `~/projects/<name>`: the stack's own start (Rust, Python,
    Node, Go, Godot or shell); a kit of git hooks and `tools/repo` that hold its rules; `tools/check`;
    the documents (README, CONTRIBUTING, CHANGELOG, CLAUDE.md, AGENTS.md, and for a public
    repository a code of conduct, security and support policies, issue forms, CODEOWNERS, Dependabot
    and CI); a first commit; and, after one yes, the GitHub repository and its settings.
  - `/repo:adopt` brings an existing repository in without overriding its own conventions, and
    later updates its kit.
  - `/repo:work` is the everyday flow: a `type/short-name` branch, conventional commits, a
    hand-written changelog entry, `tools/check`, a pull request, one fresh reviewer, then the squash
    merge. `/repo:release` takes the next semver version from the commits and cuts the release.
  - A guard before each of Claude's shell commands blocks a session link in a commit or a pull
    request anywhere; in a repository with the kit, it also blocks skipping the hooks, commits and
    pushes in a clone that isn't set up for the rules (`repo-kit setup` sets up a fresh one), commits
    and pushes on a feature-branch mainline, and pull request titles that aren't conventional.
- The global `CLAUDE.md` has a Repositories section.

- macOS support, for Apple Silicon Macs on macOS 27: `dot install`, `dot update` and `dot uninstall`
  work there as on Fedora, from a `macos/` folder beside `fedora/`. Homebrew is installed if it's
  missing, and installs what `macos/formulae.txt` and `macos/casks.txt` list: the same shell, git,
  toolchains, Neovim and apps as Fedora, without the gaming tools. Xcode comes from the
  App Store (`macos/appstore.txt`) once you're signed in there, with its licence accepted, and
  GarageBand, iMovie, Keynote, Numbers and Pages are removed (`macos/remove.txt`). Install starts
  from the bash 3.2 macOS ships and hands itself to Homebrew's.
- VSCodium has Unity's code snippets (`kleber-swf.unity-code-snippets`): `Start`, `Update`,
  `OnTriggerEnter` and the rest of Unity's messages.
- macOS's settings, in `macos/defaults.txt`, set by `dot install` where they differ and left alone
  by `dot update`: dark mode with the Graphite accent, a Dock that hides, at 48px, with no recent
  apps, no hot corners, Finder in list view with the path bar, status bar, hidden files and every
  extension showing, the fastest key repeat with held keys repeating, nothing you type changed for
  you, tap to click, no mouse acceleration, screenshots in `~/Pictures/Screenshots`, and save
  dialogs opened in full. The Dock's apps come from `macos/dock.txt`, and High Power mode and an
  always-on display on the charger from `macos/power.txt`.
- On macOS, Touch ID answers sudo, inside tmux too, through a root-owned copy of `pam_reattach` in
  `/usr/local/lib/pam`, so nothing you can write to is loaded by sudo and removing Homebrew can't
  break it, the firewall is on, FileVault being off is listed as left for you, and no analytics go
  to Apple. Firefox has the policies it has on Fedora, and is made the default browser, which macOS
  has you confirm.
- On macOS, apps started from the Dock find the shell's tools, through a launch agent that hands
  them `~/.zshenv`'s PATH. Ghostty takes Option as Alt and blurs its see-through background. Godot
  opens scripts in Neovim in a new Ghostty window, as on Fedora, and Unity opens them in VSCodium,
  as its Neovim package doesn't support macOS yet. Unity is pointed at VSCodium through a link in
  `~/.local/share/unity/code`: it writes the `.csproj` files C# completion needs only for an editor
  with "code" in its path. ArtCraft Launcher comes from its dmg.
- VSCodium has the Vim extension (`vscodevim.vim`), on Fedora and macOS alike, with AstroNvim's
  keys: Space as the leader and its file, buffer, find, LSP, git and debugger mappings on the
  VSCodium commands that do the same, `jj` and `jk` out of insert mode, Ctrl+H/J/K/L between
  splits, surround, the system clipboard, and relative line numbers. Outside the editor, where the
  extension doesn't reach, `shared/vscodium-keybindings.json` gives the explorer Neo-tree's keys
  and F7 and Ctrl+' the terminal. What VSCodium has no match for is left out: AstroNvim's own
  pickers and toggles, and `Space gg`, which opens Source Control in place of lazygit.
- On macOS, `wget` and Podman, which Fedora ships: `dot install` makes Podman's Linux VM, and
  `podman machine start` runs it when you want containers.
- On macOS, Ctrl+Cmd+Enter opens a new Ghostty window from any app, as Super+Enter does on Fedora.
  Ghostty has to be running, and macOS asks once to let it see keys (Privacy & Security >
  Accessibility).
- On macOS, Steam, from Homebrew's cask, second in the Dock as on Fedora: the client alone, so a
  game's Steamworks can be tested there. Proton, Gamescope and GameMode stay Fedora's.
- `tests/run.sh`, which runs the steps in a temp home folder with stand-ins for the system's
  commands, so it changes nothing on the machine it runs on.
- Ubuntu Server support, for 24.04 and 26.04 on ARM and Intel: `dot install`, `dot update` and
  `dot uninstall` work there, from an `ubuntu/` folder. A server gets the shell, git, tmux and
  Neovim, and nothing else: no toolchains, apps or Claude Code, no computer name and no GitHub
  sign-in, so git pulls there and doesn't commit. It links only the shared config
  `ubuntu/home.txt` names. Each tool in `ubuntu/tools.txt` is Ubuntu's own package where that's new
  enough and the project's latest release otherwise, in `~/.local/opt`, checked against the
  checksum GitHub publishes; no other package source is added. Neovim is the same config with the
  packs for Lua, shell, JSON, YAML, TOML and Markdown and only the tools Mason has as ready-made
  programs, on a machine whose `lua/machine.lua` says it's a server, which only Ubuntu links.
  Install won't run as root. `tests/container.sh` runs all of it for real in a Podman container.
- On macOS, a sketchybar bar in place of Apple's menu bar, which now hides until the pointer reaches
  the top of the screen: pills in the prompt's Kanagawa Dragon colours on a bar with nothing behind
  it, showing workspaces, the front app, memory, the processors, the battery, the date and the time,
  and Spotify's track, muted sound, a missing network and a nearly full disk only while they have
  something to say. Nothing on it can be clicked, as sketchybar's clicks don't arrive on macOS 27.
  sketchybar comes from its author's Homebrew tap, named in `macos/taps.txt` with the one formula
  trusted from it. Pro Black is the wallpaper, or plain black until macOS has fetched it.
  `dot uninstall` stops the bar and brings Apple's menu bar back.
- CMake, on Fedora and macOS, with its language in both editors: AstroNvim's CMake pack in Neovim and
  CMake Tools in VSCodium. A `cmake -B build` from the shell writes the `compile_commands.json`
  clangd reads a project's flags from, as `CMAKE_EXPORT_COMPILE_COMMANDS` is set in `.zshenv`.
- VSCodium debugs C and C++, with CodeLLDB, the debugger Neovim uses for them. The clangd extension
  has none of its own.

### Changed

- The owner's instructions for Claude, `CLAUDE.md`, are set up only where gh is signed in as the owner of the
  repository the dotfiles came from. Where they're set up already, they stay.
- On Fedora, Godot is the Godot project's own newest stable release, in `~/.local/bin/godot`,
  checked against the checksum GitHub publishes, with its launcher, icon and project file type, in
  place of Fedora's package, which falls behind (Fedora 45 stays on 4.7.1 while Godot is on 4.8).
  `dot install` removes Fedora's package. `dot update` moves Godot to each new stable release, and a
  release with no editor settings yet starts from the last one's.
- The prompt names the computer on every machine, in a pill before the folder, and no longer only
  over SSH.
- Claude's commits and pull requests carry no claude.ai session link (`attribution.sessionUrl` is
  off); `Co-Authored-By` stays.
- Claude Code asks before `rm -rf` however its flags are written (`-rf`, `-fr`, `-Rf`, `-fR`), and
  still before force-pushing or deleting a GitHub repo, and before the Unity CLI uninstalls an
  Editor or itself (`unity u` included), installs an Editor or modules (`unity i` and `unity im`
  included), accepts an Editor's terms, closes an Editor (which doesn't save), prunes Editors,
  returns a licence or sends a bug report. It no longer has to ask before Godot's MCP tools run
  code, call methods or write scripts.
- Config packages only one OS uses live in `fedora/home/` or `macos/home/`, and `home/` is linked on
  both. The GTK window-button CSS, the gaming files, the default-terminal list with
  `x-terminal-emulator`, and the `environment.d` file moved to `fedora/home/`. A home linked by the
  older layout relinks itself: the next `dot update` starts again once after pulling, as any update
  that pulls new commits now does, and removes the links the move left pointing nowhere.
- Firefox's policies are in `shared/firefox-policies.json` and VSCodium's settings in
  `shared/vscodium-settings.json`, each linked or applied where the OS's app reads it.
- Git reads where HTTPS logins are kept from `~/.config/git/credential`, a file per OS: GNOME's
  keyring on Fedora, the Keychain on macOS.
- What Claude is told about the machine it's on is a file per OS, `~/.claude/machine.md`, which
  `CLAUDE.md` reads.

- VSCodium's C# extension uses its Roslyn server in place of OmniSharp, which can't open the
  `.slnx` solutions Unity 6.6 writes. It needs the .NET 10 these dotfiles install.
- Git lists the newest branches and tags first, stashes your changes around a rebase, squashes
  `fixup!` commits and moves stacked branches with it, shows the diff under the commit message as
  you write it, and asks before running its guess at a mistyped command. On Fedora and macOS alike.
- Firefox is hardened further, on Fedora and macOS alike: tracking protection on Strict, DNS over
  HTTPS with the system's DNS to fall back on, DuckDuckGo as the default search engine, no search
  suggestions, no prompts for notifications or your location (a site can still be allowed), the
  Global Privacy Control signal, other sites told only the site you came from, no connections before
  you click, lookalike domain names in their raw form, no scripts in PDFs, and no experiments from
  Mozilla between updates. uBlock Origin also strips tracking parameters from links and hides cookie
  banners; its lists are the policy's now, set again each time Firefox starts, so change them in
  `shared/firefox-policies.json`. Firefox's password manager, and its saving of cards and addresses,
  are off: logins already saved stay in the profile but can't be reached while it's off, so export
  them from `about:logins` before running `dot install`. The last session, WebGL, DRM video, Safe
  Browsing and Sync are as they were.
- Claude's Godot MCP server runs the release the projects' editor plugin is on (`GODOT_MCP_VERSION`
  in `shared/godot.sh`, 1.1.2) instead of the latest, and `godot-toolkit` installs that release, so
  the two can't drift apart; install moves a server on another release over to it. Godot's MCP
  tools are allowed in the shared settings, and install merges allow rules like the ask and deny
  ones.
- `godot-toolkit` takes a project's path, and turns the plugin on in `project.godot`.
- The Godot commands are written for macOS too: they find Godot.app where `godot` isn't on the
  PATH, and `godot-run` runs `--headless` there, as gamescope is Linux's.

### Fixed

- A yes typed in the terminal counts. `dot install` and `dot update` took any answer about closing open apps
  as a no.
- Blockbench has its own icon on Fedora, in place of a blank one.
- The text in an open app folder is white again; a new Blur my Shell had turned it black.
- Neovim is in the Development folder again, under the name its launcher has now.
- Chromium's window buttons on Fedora are the size and distance apart they are in other windows.
- `dot update` no longer warns that uv couldn't upgrade its tools when one was installed from a file
  that's gone, names the Neovim plugins or tools that didn't update, and gives LM Studio, which it
  opens to update its ROCm engine, the time it needs to close.
- C#'s language server in Neovim stays on the last release for .NET 10, as newer ones don't install.
- Java's language server in Neovim stays on 1.63 while Mason's list has a wrong download for 1.64, so
  `dot update` no longer warns about it.
- An app in `fedora/flatpaks.txt` that's already installed for the whole system isn't installed again.
- C# can be debugged on an Apple Silicon Mac. In VSCodium, the C# extension unpacks its debugger,
  Samsung's arm64 netcoredbg, without its execute bit; `dot install` and `dot update` set it. In
  Neovim, Mason has only an Intel netcoredbg for a Mac, which one without Rosetta can't run, so
  Mason installs none there, one it left is removed, and Neovim runs a copy of the extension's, kept
  in `~/.local/opt/netcoredbg` with a `netcoredbg` command in `~/.local/bin`. Fedora keeps Mason's.
- `dot install` no longer warns that rocminfo doesn't see an AMD GPU it does see. The check stopped
  reading at the GPU, so rocminfo died writing the rest of its report, and the check took that as
  a failure.
- Claude's code-review plugin is asked for as `code-review-anthropics` again, the name Anthropic's
  directory lists it under, so `dot install` no longer warns that it can't find it.

## [1.2.0] - 2026-10-31

### Added

- Firefox gets uBlock Origin, HTTPS-only mode, and no sponsored shortcuts, stories or suggestions,
  telemetry, studies, feature pop-ups or AI features (translations stay). They're policies in
  `/etc/firefox/policies/policies.json`, from `fedora/firefox-policies.json`; telemetry and studies
  stay off, and the rest can be changed in Firefox.
- Firefox opens Firefox Home in place of Fedora's start page, restores the last session, and drops
  Fedora's shortcut from the new tab page. Fedora's bookmarks, tags and folders are removed from
  profiles that have them, as install's GitHub sign-in opens Firefox first; bookmarks you added
  stay, and the database is kept as `places.sqlite.bak`. Firefox has to be closed for that.
- Steam uses Proton-GE Latest for every game, and shows its performance monitor in full detail at
  the top left, for each account signed in. Steam has to be closed, as it writes its settings when
  it quits.

### Changed

- Install no longer asks you to make Proton-GE Steam's default yourself.
- Ptyxis, Fedora's terminal, is removed, as Ghostty replaces it.

## [1.1.0] - 2026-10-31

### Added

- The app grid fits on one page: Settings, then System, Media, Development, Create and Games
  folders that replace Fedora's own; Steam games join Games as they're installed. Edit the folders
  and their order in `fedora/app-folders.txt`.
- Blur my Shell blurs app windows in the overview too.

### Changed

- Fedora Media Writer, Clocks, Camera, Characters, Parental Controls, Calculator and Calendar are
  removed with the other unused apps.

### Fixed

- LibreOffice is removed: unoconv needed it, so it was kept. unoconv now goes with it.

## [1.0.1] - 2026-10-30

### Fixed

- Install no longer seems to freeze after the git step: dnf's checks ran as you, with their output
  hidden, so they downloaded every repo's metadata into a cache of their own and could wait on a
  question no one could see. They now run as root, read the system's cache and never wait for input.

## [1.0.0] - 2026-10-30

First release, for Fedora 44 Workstation with GNOME.

### Added

- `dot install`, `dot update` and `dot uninstall`. GNU Stow links `home/` into `~`, and any file in
  the way is kept as `.bak`.
- One GitHub sign-in through `gh` sets up git's name and email from your profile, an SSH key on
  GitHub for login and signing, and Claude's GitHub MCP server, with no token to make. Install asks
  only for the computer's name.
- System: RPM Fusion with FFmpeg, the multimedia group and its Mesa drivers; COPRs, VSCodium's repo
  and Flathub; Fedora's unused apps removed; a snapper snapshot of `/` before each `dot update`.
- Apps: Steam, Vesktop, Godot, VSCodium, Blender, Spotify (on X11), OBS Studio, Mission Center with
  nethogs and lm_sensors, ArtCraft Launcher and the JetBrains Mono Nerd Font; Firefox with
  middle-click paste off.
- GNOME: settings, Super+Enter for Ghostty, Ctrl+Alt+Del for Mission Center, Ctrl+Shift+Esc for
  btop, JetBrains Mono as the monospace font, the dock, VRR, the Performance power mode, and macOS's
  red, yellow and green window buttons, Flatpak apps included. Extensions: Dash to Dock, Blur my
  Shell (from extensions.gnome.org, with a stronger blur for app windows), Caffeine, AppIndicator
  and Coverflow Alt-Tab.
- Gaming: Steam game names and icons in GNOME, FSR4 on RDNA 4 GPUs, and Proton-GE through
  ProtonPlus.
- Shell and terminal: zsh with plugins, Starship, atuin, zoxide, fzf, Ghostty, tmux with sesh, new
  windows in the current folder and a status bar of pills at the top, and lazygit.
- Git: delta, SSH commit signing and Git LFS.
- Toolchains: mise (Node, Bun, Go, Java, Kotlin, Zig), rustup, uv, the .NET 10 SDK, and the packages
  Bevy games build against.
- Neovim: AstroNvim v6 with 17 language packs, Copilot, claudecode.nvim and Discord presence.
- Godot: Neovim as Godot's external editor with `gdscript-formatter` on save, and `godot-toolkit` to
  add the Godot MCP Toolkit plugin to a project.
- VSCodium: settings and extensions from Open VSX.
- Claude Code: settings with its own dark theme, plugins, language server plugins, and MCP servers
  for GitHub, Godot, Bevy, Blender, Playwright and REA.
- Kanagawa Dragon in Ghostty, the prompt, Neovim and VSCodium.

[2.2.0]: ../../releases/tag/v2.2.0
[2.1.0]: ../../releases/tag/v2.1.0
[2.0.0]: ../../releases/tag/v2.0.0
[1.2.0]: ../../releases/tag/v1.2.0
[1.1.0]: ../../releases/tag/v1.1.0
[1.0.1]: ../../releases/tag/v1.0.1
[1.0.0]: ../../releases/tag/v1.0.0
