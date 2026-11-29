# shared/godot.sh: godot opens scripts in neovim, through godot-nvim, and reloads scripts changed on disk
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
  godot_formatter
  godot_settings
}

godot_update() {
  godot_formatter
  godot_settings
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
# godot is closed
godot_settings() {
  local dir files f version bin
  dir=$(app_dir godot Godot)
  bin=$(godot_bin) || return 0
  if running godot Godot; then
    todo "close Godot and run dot install again, so Godot opens scripts in Neovim and reloads what Claude changes"
    return 0
  fi
  files=("$dir"/editor_settings-*.tres)
  if [[ ! -e ${files[0]} ]]; then
    version=$("$bin" --version 2>/dev/null | grep -oE '^[0-9]+\.[0-9]+') || return 0
    files=("$dir/editor_settings-$version.tres")
    mkdir -p "$dir"
    printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' >"${files[0]}"
  fi
  for f in "${files[@]}"; do godot_editor "$f"; done
}

# the editor settings install sets, and uninstall takes away again
GODOT_SETTINGS_RE='^text_editor/(external/(use_external_editor|exec_path|exec_flags)|behavior/files/auto_reload_scripts_on_external_change) = '

# godot_uninstall: godot's own script editor again, in each settings file where install set godot-nvim
godot_uninstall() {
  local f dir
  dir=$(app_dir godot Godot)
  if running godot Godot; then
    warn "Godot is open, so it still opens scripts with godot-nvim: close it and run dot uninstall again"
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
