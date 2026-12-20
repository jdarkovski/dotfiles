# tests/test_shared.sh: the shared steps on macos: its commands, folders and process names, with fedora's
# side checked where the two part
# shellcheck shell=bash
# shellcheck disable=SC2016 # a stub's body is expanded when the stub runs
# shellcheck disable=SC2030,SC2031 # each case runs in a subshell of its own, on purpose
# shellcheck disable=SC2329 # steps a case isn't about are replaced by functions that do nothing
# shellcheck source=helpers.sh
source "$(dirname "$0")/helpers.sh"

# the computer's name
(
  load macos
  stub scutil '[[ $1 == --get ]] && echo Sam'
  eq "reads the name" Sam "$(current_hostname)"
  eq "local name" Sams-Mac "$(hostname_local "Sam's Mac")"
  NEW_HOSTNAME="Sam's Mac" set_hostname >/dev/null
  called "scutil --set ComputerName Sam's Mac"
  called "scutil --set LocalHostName Sams-Mac"
  called "scutil --set HostName Sams-Mac"
  : >"$T/calls"
  NEW_HOSTNAME=Sam set_hostname
  not_called "--set"
)

# the login shell
(
  load macos
  fzf_tab() { :; }
  atuin_import() { :; }
  btop_colours() { :; }
  stub dscl 'echo "UserShell: /bin/zsh"'
  shell_install
  not_called chsh
  stub dscl 'echo "UserShell: /bin/bash"'
  shell_install >/dev/null
  called "chsh -s /bin/zsh"
)

# rust, where homebrew has no rustup-init
(
  load macos
  stub_download 'exit 0'
  stub sh
  stub rustup-init
  toolchains_rust >/dev/null
  called "https://sh.rustup.rs"
  called "-y --no-modify-path --default-toolchain stable -c rust-analyzer -c rust-src"
  not_called "rustup-init -y"
)
(
  load fedora
  stub rustup-init
  toolchains_rust >/dev/null
  called "rustup-init -y --no-modify-path --default-toolchain stable -c rust-analyzer -c rust-src"
)

# mason's intel netcoredbg, which an apple silicon mac can't run: an earlier install's is taken away
(
  load macos
  stub nvim
  mason=$HOME/.local/share/nvim/mason/packages/netcoredbg
  stub uname 'case $1 in -m) echo arm64 ;; -s) echo Darwin ;; esac'
  neovim_netcoredbg
  not_called "MasonUninstall"
  mkdir -p "$mason"
  # neovim says a command went fine whether it did or not, so what counts is whether the folder went
  eq "one that stays is a warning" 1 "$(neovim_netcoredbg 2>&1 | grep -c "couldn't remove Mason's netcoredbg")"
  called "nvim --headless +MasonUninstall netcoredbg +qa"
  stub nvim 'rm -rf "$HOME/.local/share/nvim/mason/packages/netcoredbg"'
  no "one that goes isn't" grep -q "couldn't remove" <(neovim_netcoredbg 2>&1)
  mkdir -p "$mason"
  : >"$T/calls"
  stub uname 'case $1 in -m) echo x86_64 ;; -s) echo Darwin ;; esac'
  neovim_netcoredbg
  not_called "MasonUninstall"
  rm -f "$T/bin/uname"
  load fedora
  neovim_netcoredbg
  not_called "MasonUninstall"
  # install and update both come to it, once mason has installed its tools
  neovim_kotlin() { :; }
  neovim_netcoredbg() { echo netcoredbg; }
  eq "install comes to it" netcoredbg "$(neovim_install | tail -n 1)"
  eq "update too" netcoredbg "$(neovim_update | tail -n 1)"
)

# godot
eq "mac formatter" '^gdscript-formatter-.*-macos-aarch64\.zip$' "$(load macos && godot_formatter_asset)"
eq "fedora formatter" '^gdscript-formatter-.*-linux-x86_64\.zip$' "$(load fedora && godot_formatter_asset)"
(
  load macos
  stub godot 'echo 4.7.2.stable.official'
  stub pgrep 'exit 1'
  godot_settings >/dev/null
  f="$HOME/Library/Application Support/Godot/editor_settings-4.7.tres"
  ok "godot's settings on the mac" grep -qxF "text_editor/external/exec_path = \"$HOME/.local/bin/godot-nvim\"" "$f"
  stub pgrep '[[ $2 == Godot ]]'
  rm -f "$f"
  godot_settings
  no "godot open, settings left" test -e "$f"
)

# godot itself, on linux: the newest stable release, a new release's settings started from the last one's
eq "godot tag" 4.8.stable "$(load fedora && godot_tag_version 4.8-stable)"
eq "godot point tag" 4.7.2.stable "$(load fedora && godot_tag_version 4.7.2-stable)"
(
  load fedora
  stub uname 'echo x86_64'
  re=$(godot_engine_asset)
  ok "the standard build" grep -qE "$re" <<<Godot_v4.8-stable_linux.x86_64.zip
  no "not the .net build" grep -qE "$re" <<<Godot_v4.8-stable_mono_linux_x86_64.zip
  no "not the 32-bit build" grep -qE "$re" <<<Godot_v4.8-stable_linux.x86_32.zip
)
(
  load fedora
  stub pgrep 'exit 1'
  stub rpm 'exit 1'
  godot_launcher() { echo "launcher $1" >>"$T/calls"; }
  stub uname 'echo x86_64'
  stub_download zip
  sum=$(sha256sum "$T/download" | awk '{ print $1 }')
  release() { printf '{"tag_name":"%s","assets":[{"name":"Godot_v4.8-stable_linux.x86_64.zip","browser_download_url":"https://example.invalid/g.zip","digest":"sha256:%s"}]}' "$1" "$2"; }
  gh_release() { release 4.8-stable "$sum"; }
  stub unzip 'while (($#)); do [[ $1 == -d ]] && d=$2; shift; done; mkdir -p "$d"
printf "#!/bin/bash\necho 4.8.stable.official.abc\n" >"$d/Godot_v4.8-stable_linux.x86_64"'
  godot_engine >/dev/null
  eq "installs the newest" 4.8.stable.official.abc "$("$HOME/.local/bin/godot" --version)"
  called "launcher 4.8-stable"
  : >"$T/calls"
  stub unzip 'echo unzip >>"$T/calls"'
  godot_engine >/dev/null
  not_called unzip
  gh_release() { release 3.6.3-stable "$sum"; }
  godot_engine 2>/dev/null
  eq "a 3.x release isn't an update" 4.8.stable.official.abc "$("$HOME/.local/bin/godot" --version)"
  gh_release() { release 4.9-stable 0000; }
  : >"$T/calls"
  ok "a bad checksum is said" grep -qF "doesn't match" <(godot_engine 2>&1)
  not_called unzip
  eq "and nothing is installed" 4.8.stable.official.abc "$("$HOME/.local/bin/godot" --version)"
)
(
  load fedora
  stub pgrep 'exit 1'
  stub godot 'echo 4.8.stable.official'
  d=$HOME/.config/godot
  mkdir -p "$d"
  printf '[resource]\nmine = 1\n' >"$d/editor_settings-4.6.tres"
  printf '[resource]\nmine = 2\n' >"$d/editor_settings-4.7.tres"
  godot_settings >/dev/null
  ok "4.8 starts from 4.7's settings" grep -qx 'mine = 2' "$d/editor_settings-4.8.tres"
  ok "and gets neovim" grep -qF 'godot-nvim' "$d/editor_settings-4.8.tres"
)

# rocm: a gpu rocminfo lists is no warning, however long its report goes on after it
(
  load fedora
  amd_gpu() { :; }
  stub rpm 'exit 0'
  stub rocminfo 'printf "  Name:                    gfx1201\n"; yes "  Name:                    more" | head -n 200000'
  eq "the gpu is seen" "" "$(rocm_install 2>&1)"
  stub rocminfo 'printf "  Name:                    AMD Ryzen\n"'
  ok "no gpu is said" grep -qF "doesn't see your gpu" <(rocm_install 2>&1)
)

# the godot mcp toolkit: a todo only for a release newer than the pin
(
  load fedora
  gh_tag() { echo "v$GODOT_MCP_VERSION"; }
  godot_mcp_release
  eq "the pin is the newest" 0 "${#TODOS[@]}"
  gh_tag() { echo v99.0.0; }
  godot_mcp_release
  ok "a newer release is said" grep -qF 99.0.0 <<<"${TODOS[*]}"
)

# lm studio, open under its macos name
(
  load macos
  mkdir -p "$HOME/.lmstudio"
  echo '{}' >"$HOME/.lmstudio/settings.json"
  stub pgrep '[[ $2 == "LM Studio" ]]'
  lmstudio_settings
  [[ ${TODOS[*]} == *"quit LM Studio"* ]] || fail "lm studio open: a todo"
  eq "lm studio's settings left while it's open" '{}' "$(cat "$HOME/.lmstudio/settings.json")"
)

# blender's folder, for the mcp add-ons
(
  load macos
  stub pgrep 'exit 1'
  stub uvx
  stub blender '[[ $1 == --version ]] && echo "Blender 5.3.0"'
  claude_blender >/dev/null 2>&1 || true
  called "--addons-dir $HOME/Library/Application Support/Blender/5.3/scripts/addons"
)
(
  mkdir -p "$HOME/Library/Application Support/Blender/5.3/extensions/blender_lab/mcp"
  echo 'version = "1.2.0"' >"$HOME/Library/Application Support/Blender/5.3/extensions/blender_lab/mcp/blender_manifest.toml"
  stub uname 'echo Darwin'
  stub git
  stub uvx
  "$REPO/home/claude/.local/bin/blender-lab-mcp"
  called "blender_mcp.git@v1.2.0"
)
rm -f "$T/bin/uname" "$T/bin/git" "$T/bin/uvx"

# playwright's chromium, where macos caches it
(
  load macos
  for c in claude cargo npx uvx; do stub "$c"; done
  stub gh 'exit 1'
  stub_download ''
  stub blender 'echo "Blender 4.0.0"'
  stub pgrep 'exit 1'
  mkdir -p "$HOME/Library/Caches/ms-playwright/chromium-1"
  claude_servers >/dev/null 2>&1
  not_called "install-browser"
)
(
  load macos
  for c in claude cargo npx uvx; do stub "$c"; done
  stub gh 'exit 1'
  stub_download ''
  stub blender 'echo "Blender 4.0.0"'
  stub pgrep 'exit 1'
  rm -rf "$HOME/Library/Caches/ms-playwright"
  mkdir -p "$HOME/.cache/ms-playwright/chromium-1"
  claude_servers >/dev/null 2>&1
  called "install-browser chromium"
)

# with chromium installed, playwright drives that one, and needs no browser of its own
(
  load macos
  stub npx
  stub claude 'if [[ "$*" == "mcp get playwright" ]]; then
  [[ -e $T/removed ]] && exit 1
  printf "playwright:\n  Args: -y @playwright/mcp@latest --browser chromium --isolated\n"
elif [[ "$*" == *"remove"* ]]; then touch "$T/removed"; fi'
  mkdir -p "$APPS/Chromium.app/Contents/MacOS"
  printf '#!/bin/sh\n' >"$APPS/Chromium.app/Contents/MacOS/Chromium"
  chmod +x "$APPS/Chromium.app/Contents/MacOS/Chromium"
  claude_playwright "$T/none" >/dev/null
  not_called "install-browser"
  called "claude mcp remove --scope user playwright"
  called "claude mcp add --scope user playwright -- npx -y @playwright/mcp@latest --browser chromium --isolated --executable-path $APPS/Chromium.app/Contents/MacOS/Chromium"
  # one you set up yourself stays
  stub claude 'printf "playwright:\n  Args: -y @playwright/mcp@latest --browser firefox\n"'
  : >"$T/calls"
  claude_playwright "$T/none" >/dev/null
  not_called "mcp remove"
  not_called "mcp add"
  rm -rf "$APPS/Chromium.app"
)
# chromium gone while claude stays: a server on it moves to playwright's own, and one on a browser that's there stays
(
  load macos
  stub npx
  stub claude 'if [[ "$*" == "mcp get playwright" ]]; then
  [[ -e $T/removed ]] && exit 1
  printf "playwright:\n  Args: -y @playwright/mcp@latest --browser chromium --isolated --executable-path $(cat "$T/browser")\n"
elif [[ "$*" == *"remove"* ]]; then touch "$T/removed"; fi'
  rm -f "$T/removed"
  echo /bin/sh >"$T/browser"
  claude_playwright "$T/none" >/dev/null
  not_called "mcp remove"
  echo "$T/gone/chromium-browser" >"$T/browser"
  claude_playwright "$T/none" >/dev/null
  called "claude mcp remove --scope user playwright"
  grep -qx "claude mcp add --scope user playwright -- npx -y @playwright/mcp@latest --browser chromium --isolated" "$T/calls" || fail "on playwright's own again"
)

# a flatpak installed for the whole system isn't installed again
(
  load fedora
  stub flatpak 'case "$*" in
  "remotes --user --columns=name") echo flathub ;;
  *--user*Obsidian*) exit 1 ;;
  "info "*Obsidian*) exit 0 ;;
  info*) exit 1 ;;
esac'
  apps_flatpaks >/dev/null
  called "flatpak install --user -y --noninteractive flathub io.missioncenter.MissionCenter com.spotify.Client org.prismlauncher.PrismLauncher com.heroicgameslauncher.hgl"
)

# macos: an app that opens files in neovim, and each type given to it once
(
  load macos
  mkdir -p "$APPS/Ghostty.app"
  # shellcheck disable=SC2034 # macos/apps.sh reads it
  NEOVIM_APP=$T/Applications/Neovim.app FILE_TYPES_SET=$T/state/file-types LSREGISTER=lsregister
  stub nvim
  stub osacompile 'mkdir -p "$2/Contents/Resources"; : >"$2/Contents/Info.plist"'
  for c in plutil codesign lsregister; do stub "$c"; done
  stub duti '[[ $3 != .zig ]]'
  : >"$T/calls"
  neovim_app >/dev/null
  ok "made" test -f "$NEOVIM_APP/Contents/Resources/dotfiles.applescript"
  called "lsregister -f $NEOVIM_APP"
  out=$(file_types 2>&1)
  called "duti -s dev.dotfiles.neovim .json all"
  ok "says what it couldn't set" grep -q "types of file: zig$" <<<"$out"
  : >"$T/calls"
  neovim_app
  file_types >/dev/null 2>&1
  not_called "osacompile"
  not_called ".json all"
  called "duti -s dev.dotfiles.neovim .zig all"
  for t in html pdf png mp4; do no "$t isn't neovim's" grep -qx "$t" "$FILE_TYPES_SET"; done
)

# uv's tools are upgraded, but for one whose file is gone
(
  load fedora
  mkdir -p "$T/uv/kept" "$T/uv/gone" "$T/uv/local"
  echo 'requirements = [{ name = "kept" }]' >"$T/uv/kept/uv-receipt.toml"
  printf '[tool]\nrequirements = [{ name = "gone", path = "%s/no.whl" }]\n' "$T" >"$T/uv/gone/uv-receipt.toml"
  printf '[tool]\nrequirements = [{ name = "local", editable = "%s" }]\n' "$T" >"$T/uv/local/uv-receipt.toml"
  stub uv '[[ "$*" != "tool dir" ]] || echo "$T/uv"'
  uv_tools_update
  called "uv tool upgrade kept local"
)

# neovim says which of its tools failed
(
  load fedora
  stub nvim '[[ $* == *tools* ]] || exit 0; echo "jdtls, taplo" >"$DOT_FAILED"; exit 1'
  out=$(neovim_update 2>&1)
  ok "names them" grep -q "some of Neovim's language tools didn't update, so the versions you have stay: jdtls, taplo" <<<"$out"
  no "not the plugins" grep -q "plugins didn't" <<<"$out"
)

# godot-nvim: a new ghostty window, as each os opens one
mkdir -p "$T/proj"
touch "$T/proj/project.godot"
stub nvim 'exit 1'
stub git 'exit 1'
stub uname 'echo Darwin'
stub open
"$REPO/home/godot/.local/bin/godot-nvim" "$T/proj" "$T/proj/a.gd" 3 1
called "open -na Ghostty.app --args --quit-after-last-window-closed=true -e nvim"
stub uname 'echo Linux'
stub ghostty
"$REPO/home/godot/.local/bin/godot-nvim" "$T/proj" "$T/proj/a.gd" 3 1
called "ghostty +new-window -e nvim"
# with no XDG_RUNTIME_DIR, as on macos, a neovim serving the project is still found, under ~/.local/state;
# a socket's path can't be long, so this home is a short one
short=$(mktemp -d /tmp/dot.XXXXXX)
stub uname 'echo Darwin'
sum=$(printf '%s' "$T/proj" | sha256sum)
mkdir -p "$short/.local/state/godot-nvim"
python3 -c 'import socket, sys; socket.socket(socket.AF_UNIX).bind(sys.argv[1])' "$short/.local/state/godot-nvim/${sum:0:16}.sock"
stub nvim 'exit 0'
: >"$T/calls"
HOME=$short "$REPO/home/godot/.local/bin/godot-nvim" "$T/proj" "$T/proj/a.gd" 3 1
rm -rf "$short"
called "nvim --server $short/.local/state/godot-nvim/${sum:0:16}.sock --remote-expr"
not_called "open -na"
ok "lua agrees on the socket" grep -qF 'XDG_RUNTIME_DIR or (vim.env.HOME .. "/.local/state")' "$REPO/home/nvim/.config/nvim/lua/godot.lua"


# blender's launcher is linked on macos whether or not the app is there: without it the step stops
# quietly, and the run goes on
(
  load macos
  set -euo pipefail
  stub blender 'exit 127'
  claude_blender
  echo reached >"$T/reached"
)
ok "no blender app: the run goes on" test -f "$T/reached"

# fedora: an update that moved the gtk package gives flatpak apps the new folder, not only install
(
  load fedora
  apps_releases() { :; }
  font_install() { :; }
  stub flatpak '[[ "$*" == "override --user --show" ]] && printf "%s\n" "filesystems=$DOTFILES/home/gtk:ro;xdg-config/gtk-4.0:ro;"; exit 0'
  apps_update >/dev/null 2>&1
  called "flatpak override --user --filesystem=xdg-config/gtk-4.0:ro --filesystem=xdg-config/gtk-3.0:ro --filesystem=$DOTFILES/fedora/home/gtk:ro"
)
