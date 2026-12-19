# dotfiles

One command to set up a fresh machine: apps, desktop, shell, Neovim, games and Claude Code.

![The desktop: Ghostty with tmux in front of Neovim, over the dock](docs/images/desktop.webp)

Works on **Fedora Workstation 45** (GNOME), **macOS 27** (Apple Silicon) and **Ubuntu Server 24.04 and
26.04**, which gets the shell, git, tmux and Neovim alone.

## What you get

- **Desktop:** GNOME with a dock, blur, macOS-style window buttons and an app grid sorted into folders.
  On macOS, a bar of its own in place of Apple's.
- **Terminal:** Ghostty, zsh, Starship, tmux, and quicker tools such as eza, bat, fzf and zoxide.
- **Code:** Neovim (AstroNvim) and VSCodium with the same keys, and Node, Go, Rust, Python, Java, Zig
  and .NET.
- **Apps:** a hardened Firefox, Chromium, Steam, Vesktop, Spotify, OBS Studio, Blender, Godot, Unity and
  more.
- **AI:** Claude Code with its plugins and MCP servers, and LM Studio for local models.
- **One theme:** Kanagawa Dragon, in the terminal, the prompt and both editors.

Take all of it or only some: see [Modules](#modules).

| Neovim | Apps, sorted |
| --- | --- |
| ![Neovim with the file tree open](docs/images/neovim.webp) | ![The app grid, in folders](docs/images/apps.webp) |

The [reference](docs/reference.md) lists every app and setting.

## Install

Fork this repository first, as your machines follow your copy, and put your GitHub name in place of
`<your-account>`. `home/claude/.claude/CLAUDE.md` holds my own instructions for Claude: replace them with
yours.

**Fedora**

```sh
sudo dnf install -y git gh
gh auth login --web --git-protocol https --scopes admin:public_key,admin:ssh_signing_key
gh repo clone <your-account>/dotfiles ~/dotfiles
~/dotfiles/install.sh
```

<details>
<summary><b>macOS</b></summary>

Sign in to the App Store first, so Xcode can install.

```sh
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
eval "$(/opt/homebrew/bin/brew shellenv)"
brew install gh
gh auth login --web --git-protocol https --scopes admin:public_key,admin:ssh_signing_key
gh repo clone <your-account>/dotfiles ~/dotfiles
~/dotfiles/install.sh
```

</details>

<details>
<summary><b>Ubuntu Server</b></summary>

Run this as yourself, not as root.

```sh
sudo apt-get install -y git
git clone https://github.com/<your-account>/dotfiles ~/dotfiles
~/dotfiles/install.sh
```

</details>

On Fedora and macOS it first asks which [modules](#modules) you want. It ends with a list of what's left for
you, such as logging out and back in. Running it again only does what's missing.

## Modules

The terminal, git, Neovim and Firefox are always there. The rest you pick, on Fedora and macOS:

| Module | Has |
| --- | --- |
| Desktop look | The dock, blur, dark style, window buttons and app folders; on macOS the bar, the Dock and dark mode |
| Programming | Languages, VSCodium, Chromium and Neovim's language tools |
| Game dev | Godot, Unity, Blender and Blockbench. Turns on Programming |
| Gaming | Steam, Heroic and Prism Launcher, and on Fedora Proton-GE and Lutris |
| Creative | Blender, OBS Studio, HandBrake and ArtCraft |
| Claude Code | Claude Code with its plugins, skills and servers. Turns on Programming |
| Local AI | LM Studio, and ROCm on an AMD GPU |
| Social | Vesktop, Spotify and Obsidian |

Change your mind with `dot modules`, or on Fedora with Modules… in the top bar's menu. Turning one off
lists what it would uninstall and asks first. Your files, saves and projects stay.

![The modules window, and the top bar's menu](docs/images/modules.webp)

## Everyday use

| Command | Does |
| --- | --- |
| `dot install` | Sets everything up, and applies what you change here |
| `dot update` | Updates the dotfiles, packages, apps and tools |
| `dot modules` | Turns modules on and off |
| `dot uninstall` | Removes the links and puts your old files back |

On Fedora, an icon in the top bar shows what's waiting and updates it all, with no terminal.

![The update window, and the top bar's menu](docs/images/update.webp)

Each update on Fedora starts with a snapshot of `/`. To undo one, find its number with
`sudo snapper -c root list`, then run `sudo snapper -c root undochange <number>..0`.

## Make it yours

Edit a list, then run `dot install`:

| To change | Edit |
| --- | --- |
| What's in a module | The `@module` tags in the lists below |
| Packages | `fedora/packages.txt`, `macos/formulae.txt`, `macos/casks.txt` or `ubuntu/packages.txt` |
| Desktop settings | `fedora/gsettings.txt` or `macos/defaults.txt` |
| App folders | `fedora/app-folders.txt` |
| Config files | `home/<app>/`, laid out as in `~` |

The rest are in the [reference](docs/reference.md#changing-things). `tests/run.sh` checks your changes
without touching your machine.
