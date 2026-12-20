# shared/godot.sh: on linux, godot itself, the godot project's newest stable build; godot opens scripts in neovim, through godot-nvim, and reloads scripts changed on disk
# (by claude, say), in every editor settings file it has; gdscript-formatter, for neovim and claude's godot
# plugin; and the helpers godot-toolkit, godot-project, godot-run and godot-check share, beside
# shared/platform.sh's. written for linux and macos, and for macos's bash 3.2
# shellcheck shell=bash

# the godot mcp toolkit's release: claude's godot server (claude.sh) and the editor plugin godot-toolkit puts
# in projects are released together, so both stay on this one. move it on by hand, then run dot install
# and godot-toolkit in each project
GODOT_MCP_VERSION=1.1.2
GODOT_MCP_PLUGIN=res://addons/godot_mcp_toolkit/plugin.cfg

godot_install() {
  godot_engine
  godot_formatter
  godot_settings
}

godot_update() {
  godot_engine
  godot_formatter
  godot_settings
  godot_mcp_release
}

# godot_engine: on linux, the godot project's newest stable release in ~/.local/bin/godot, ahead of a
# distro's on the PATH, with its launcher, icon and project file type; fedora's package falls behind (45
# stays on 4.7.1 while godot is on 4.8). macos has homebrew's cask, which brew keeps on the newest
godot_engine() {
  local bin=$HOME/.local/bin/godot json tag have="" url digest tmp file
  [[ $(os_id) != macos ]] || return 0
  json=$(gh_release godotengine/godot) || json=""
  tag=$(jq -r '.tag_name // empty' <<<"$json" 2>/dev/null) || tag=""
  # the latest release is a 4.x stable one; a 3.x maintenance release marked latest is no update
  if [[ ! $tag =~ ^[4-9]\.[0-9.]+-stable$ ]]; then
    warn "couldn't look up godot's newest stable release${tag:+ (got $tag)}"
    return 0
  fi
  if [[ -x $bin ]]; then have=$("$bin" --version 2>/dev/null) || have=""; fi
  if [[ $have != "$(godot_tag_version "$tag")".* ]]; then
    IFS=$'\t' read -r url digest < <(jq -r --arg re "$(godot_engine_asset)" \
      '[.assets[] | select(.name | test($re))][0] | select(. != null) | [.browser_download_url, (.digest // "")] | @tsv' \
      <<<"$json") || true
    tmp=$(mktemp -d)
    say "installing godot ${tag%-stable}${have:+ (in place of ${have%%.stable*})}"
    if [[ -z ${url:-} ]] || ! fetch "$url" "$tmp/godot.zip"; then
      warn "couldn't download godot ${tag%-stable}"
    elif [[ ${digest:-} != sha256:* || $(sha256sum "$tmp/godot.zip" | awk '{ print $1 }') != "${digest#sha256:}" ]]; then
      warn "godot ${tag%-stable}'s download doesn't match the checksum github publishes for it, so it isn't installed"
    elif ! unzip -q "$tmp/godot.zip" -d "$tmp/zip" ||
      ! file=$(find "$tmp/zip" -type f -name 'Godot_v*' | head -n 1) || [[ -z $file ]]; then
      warn "godot's zip has no godot in it"
    else
      mkdir -p "$(dirname "$bin")"
      # a new file moved into place, so a godot that's open keeps running the old one
      install -m 755 "$file" "$bin.new" && mv -f "$bin.new" "$bin"
      [[ -n $have ]] || installed_note tool godot
      if running godot Godot; then todo "Godot is open on its old release: close it and open it again"; fi
    fi
    rm -rf "$tmp"
  fi
  [[ -x $bin ]] || return 0
  godot_launcher "$tag"
  if have rpm && rpm -q --quiet godot; then
    todo "Fedora's older godot package is still installed beside Godot ${tag%-stable}: run dot install to remove it"
  fi
}

# godot_tag_version <tag>: how godot --version starts for a release tag: 4.8-stable is 4.8.stable
godot_tag_version() { printf '%s.stable\n' "${1%-stable}"; }

# godot_engine_asset: the name of godot's release zip for this machine, as a regex; the .net builds are
# named _mono_, so they don't match
godot_engine_asset() {
  case $(uname -m) in
    aarch64 | arm64) echo '^Godot_v[0-9.]+-stable_linux\.arm64\.zip$' ;;
    *) echo '^Godot_v[0-9.]+-stable_linux\.x86_64\.zip$' ;;
  esac
}

# godot_launcher <tag>: godot in gnome's app grid with its icon, and project.godot files opening in it, from
# the release's own desktop and mime files, as fedora's package has them; gnome's dock finds it by the same
# name, org.godotengine.Godot.desktop. fetched again only when the release moves on
godot_launcher() {
  local tag=$1 share=${XDG_DATA_HOME:-$HOME/.local/share} raw tmp
  local entry stamp icon mime
  entry=$share/applications/org.godotengine.Godot.desktop
  icon=$share/icons/hicolor/scalable/apps/godot.svg
  mime=$share/mime/packages/org.godotengine.Godot.xml
  stamp=$share/godot-launcher.tag
  [[ -f $entry && -f $icon && -f $mime && $(cat "$stamp" 2>/dev/null) == "$tag" ]] && return 0
  raw=https://raw.githubusercontent.com/godotengine/godot/$tag
  tmp=$(mktemp -d)
  if fetch "$raw/misc/dist/linux/org.godotengine.Godot.desktop" "$tmp/godot.desktop" &&
    fetch "$raw/misc/dist/linux/org.godotengine.Godot.xml" "$tmp/godot.xml" &&
    fetch "$raw/misc/logo/icon.svg" "$tmp/godot.svg"; then
    say "adding godot ${tag%-stable}'s launcher to the app grid"
    mkdir -p "${entry%/*}" "${icon%/*}" "${mime%/*}"
    sed "s|^Exec=.*|Exec=\"$HOME/.local/bin/godot\" %f|" "$tmp/godot.desktop" >"$entry"
    cp -f "$tmp/godot.svg" "$icon"
    cp -f "$tmp/godot.xml" "$mime"
    printf '%s\n' "$tag" >"$stamp"
    if have update-desktop-database; then update-desktop-database -q "${entry%/*}" || true; fi
    if have update-mime-database; then update-mime-database "$share/mime" >/dev/null 2>&1 || true; fi
    if have gtk-update-icon-cache; then gtk-update-icon-cache -qtf "$share/icons/hicolor" >/dev/null 2>&1 || true; fi
  else
    warn "couldn't download godot's launcher and icon"
  fi
  rm -rf "$tmp"
}

# godot_mcp_release: a todo when the godot mcp toolkit has a release newer than GODOT_MCP_VERSION; the pin
# stays, so claude's server and the plugin in projects move on together, by hand
godot_mcp_release() {
  local tag
  tag=$(gh_tag npgamedev/godot-mcp-toolkit) || tag=""
  tag=${tag#v}
  [[ -n $tag && $tag != "$GODOT_MCP_VERSION" ]] || return 0
  [[ $(printf '%s\n' "$GODOT_MCP_VERSION" "$tag" | sort -V | tail -n 1) == "$tag" ]] || return 0
  todo "the Godot MCP toolkit $tag is out, and these dotfiles pin $GODOT_MCP_VERSION: raise GODOT_MCP_VERSION in shared/godot.sh, run dot update, then godot-toolkit in each project"
}

# godot_bin: the godot binary: $GODOT, godot or godot4 on the PATH, or Godot.app on macos
godot_bin() {
  local app
  if [[ -n ${GODOT:-} ]]; then
    echo "$GODOT"
    return 0
  fi
  if have godot; then
    command -v godot
    return 0
  fi
  if have godot4; then
    command -v godot4
    return 0
  fi
  for app in "${APPS:-/Applications}/Godot.app" "$HOME/Applications/Godot.app"; do
    if [[ -x $app/Contents/MacOS/Godot ]]; then
      echo "$app/Contents/MacOS/Godot"
      return 0
    fi
  done
  return 1
}

# godot_project [dir]: the godot project dir is in: it, a parent, or its ./game
godot_project() {
  local start dir
  start=$(cd "${1:-$PWD}" 2>/dev/null && pwd) || return 1
  dir=$start
  while :; do
    if [[ -f $dir/project.godot ]]; then
      echo "$dir"
      return 0
    fi
    [[ $dir != / ]] || break
    dir=$(dirname "$dir")
  done
  if [[ -f $start/game/project.godot ]]; then
    echo "$start/game"
    return 0
  fi
  return 1
}

# godot_formatter: gdscript-formatter's newest release in ~/.local/bin, which neovim runs on save and
# claude's godot plugin after its edits
godot_formatter() {
  local bin=$HOME/.local/bin/gdscript-formatter tag url tmp file have=""
  tag=$(gh_tag GDQuest/GDScript-formatter) || tag=""
  [[ -n $tag ]] || { warn "couldn't look up gdscript-formatter's newest release"; return 0; }
  if [[ -x $bin ]]; then have=$("$bin" --version 2>/dev/null) || have=""; fi
  [[ -n $have && $have == *"${tag#v}"* ]] && return 0
  url=$(gh_asset GDQuest/GDScript-formatter "$(godot_formatter_asset)") || url=""
  tmp=$(mktemp -d)
  say "installing gdscript-formatter $tag"
  if [[ -n $url ]] && fetch "$url" "$tmp/formatter.zip" && unzip -q "$tmp/formatter.zip" -d "$tmp/zip"; then
    file=$(find "$tmp/zip" -type f -name 'gdscript-formatter*' | head -n 1)
    if [[ -n $file ]]; then
      mkdir -p "$(dirname "$bin")"
      install -m 755 "$file" "$bin"
    else
      warn "gdscript-formatter's zip has no gdscript-formatter in it"
    fi
  else
    warn "couldn't download gdscript-formatter"
  fi
  rm -rf "$tmp"
}

# godot_formatter_asset: the name of gdscript-formatter's release file for this os, as a regex
godot_formatter_asset() {
  if [[ $(os_id) == macos ]]; then
    echo '^gdscript-formatter-.*-macos-aarch64\.zip$'
  else
    echo '^gdscript-formatter-.*-linux-x86_64\.zip$'
  fi
}

# godot_settings: godot's external editor set to godot-nvim, and scripts changed on disk reloaded, while
# godot is closed. a godot whose release has no settings file yet starts from the newest one there is, so
# moving to a new release keeps your settings
godot_settings() {
  local dir files f version bin current last
  dir=$(app_dir godot Godot)
  bin=$(godot_bin) || return 0
  if running godot Godot; then
    todo "close Godot and run dot install again, so Godot opens scripts in Neovim and reloads what Claude changes"
    return 0
  fi
  version=$("$bin" --version 2>/dev/null | grep -oE '^[0-9]+\.[0-9]+') || version=""
  if [[ -n $version && ! -e $dir/editor_settings-$version.tres ]]; then
    current=$dir/editor_settings-$version.tres
    mkdir -p "$dir"
    last=$(godot_settings_newest "$dir")
    if [[ -n $last ]]; then
      say "starting godot $version's settings from $(basename "$last")"
      cp "$last" "$current"
    else
      printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' >"$current"
    fi
  fi
  files=("$dir"/editor_settings-*.tres)
  [[ -e ${files[0]} ]] || return 0
  for f in "${files[@]}"; do godot_editor "$f"; done
}

# godot_settings_newest <dir>: the editor settings file of the newest godot release in dir, if any
godot_settings_newest() {
  local f newest
  newest=$(for f in "$1"/editor_settings-*.tres; do
    if [[ -f $f ]]; then basename "$f"; fi
  done | sort -V | tail -n 1)
  if [[ -n $newest ]]; then echo "$1/$newest"; fi
}

# the editor settings install sets, and uninstall takes away again
GODOT_SETTINGS_RE='^text_editor/(external/(use_external_editor|exec_path|exec_flags)|behavior/files/auto_reload_scripts_on_external_change) = '

# godot_uninstall: godot's own script editor again, in each settings file where install set godot-nvim
godot_uninstall() {
  local f dir
  dir=$(app_dir godot Godot)
  if running godot Godot; then
    warn "Godot is open, so it still opens scripts with godot-nvim: close it and run $(undo_again game-dev/godot)"
    MODULES_AGAIN+=(game-dev/godot)
    return 0
  fi
  for f in "$dir"/editor_settings-*.tres; do
    [[ -f $f ]] || continue
    grep -qE '^text_editor/external/exec_path = ".*/godot-nvim"$' "$f" || continue
    say "giving godot its own script editor back in $(basename "$f")"
    grep -vE "$GODOT_SETTINGS_RE" "$f" >"$f.new" || true
    mv -f "$f.new" "$f"
  done
}

# godot_editor <settings file>: godot-nvim as godot's external editor, and scripts changed on disk
# reloaded without asking; the other settings stay
godot_editor() {
  local want line missing=0
  want=$(printf '%s\n' \
    'text_editor/external/use_external_editor = true' \
    "text_editor/external/exec_path = \"$HOME/.local/bin/godot-nvim\"" \
    'text_editor/external/exec_flags = "{project} {file} {line} {col}"' \
    'text_editor/behavior/files/auto_reload_scripts_on_external_change = true')
  while read -r line; do grep -qxF "$line" "$1" || missing=1; done <<<"$want"
  ((missing)) || return 0
  say "setting godot's external editor to neovim, and reloading changed scripts, in $(basename "$1")"
  {
    grep -vE "$GODOT_SETTINGS_RE" "$1" || true
    echo "$want"
  } >"$1.new"
  mv -f "$1.new" "$1"
}

# godot_mcp_addon <project>: the godot mcp toolkit's editor plugin, at GODOT_MCP_VERSION, in the project's
# addons, replacing another copy, and turned on in project.godot
godot_mcp_addon() {
  local project=$1 cfg have="" url tmp
  cfg=$project/addons/godot_mcp_toolkit/plugin.cfg
  if [[ -f $cfg ]]; then have=$(sed -n 's/^version="\(.*\)"$/\1/p' "$cfg"); fi
  if [[ $have == "$GODOT_MCP_VERSION" ]]; then
    say "the godot mcp toolkit $GODOT_MCP_VERSION is already in $project"
  else
    url=$(gh_asset npgamedev/godot-mcp-toolkit '^godot-mcp-toolkit-.*\.zip$' "v$GODOT_MCP_VERSION") || url=""
    [[ -n $url ]] || { warn "couldn't find the godot mcp toolkit's $GODOT_MCP_VERSION release"; return 1; }
    tmp=$(mktemp -d)
    if ! fetch "$url" "$tmp/toolkit.zip" || ! unzip -q "$tmp/toolkit.zip" -d "$tmp/zip" ||
      [[ ! -f $tmp/zip/addons/godot_mcp_toolkit/plugin.cfg ]]; then
      rm -rf "$tmp"
      warn "couldn't get the godot mcp toolkit $GODOT_MCP_VERSION from $url"
      return 1
    fi
    say "putting the godot mcp toolkit $GODOT_MCP_VERSION${have:+ (in place of $have)} in $project"
    rm -rf "$project/addons/godot_mcp_toolkit"
    mkdir -p "$project/addons"
    mv "$tmp/zip/addons/godot_mcp_toolkit" "$project/addons/"
    rm -rf "$tmp"
  fi
  godot_plugin_on "$project" "$GODOT_MCP_PLUGIN"
}

# godot_plugin_on <project> <res://…/plugin.cfg>: the editor plugin turned on in project.godot; the plugin
# registers its own autoloads when the editor next opens the project
godot_plugin_on() {
  local file=$1/project.godot plugin=$2
  grep -qF "\"$plugin\"" "$file" && return 0
  say "turning on $plugin in $(basename "$1")"
  awk -v p="\"$plugin\"" '
    /^\[/ { if (insec && !done) { print "enabled=PackedStringArray(" p ")"; print ""; done = 1 }
            insec = ($0 == "[editor_plugins]") }
    insec && /^enabled=PackedStringArray\(/ {
      if ($0 ~ /\(\)$/) sub(/\(\)$/, "(" p ")"); else sub(/\)$/, ", " p ")")
      done = 1
    }
    { print }
    END {
      if (insec && !done) print "enabled=PackedStringArray(" p ")"
      else if (!done) { print ""; print "[editor_plugins]"; print ""; print "enabled=PackedStringArray(" p ")" }
    }' "$file" >"$file.new" && mv -f "$file.new" "$file"
  if running godot Godot; then
    todo "Godot is open: reload the project there (Project → Reload Current Project) without saving it first, so it picks up $plugin"
  fi
}
