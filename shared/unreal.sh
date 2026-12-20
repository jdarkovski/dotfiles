# shared/unreal.sh: unreal engine, which epic has behind a sign-in, so you download it and this does the rest: on
# fedora unreal-install unpacks it and puts it among the apps, on macos epic's launcher installs it, and
# unreal-project sets a project up for claude, through the server epic has in the editor, and for vscodium and neovim
# shellcheck shell=bash

# the c++ skills claude gets in unreal projects (quodsoler/unreal-engine-skills), at a commit that's been read. move it
# on by hand, once what's new has been too
UNREAL_SKILLS=f3742d7b688690810df369802b90430324e380b9

unreal_install() {
  local engine
  if engine=$(unreal_engine); then
    if [[ $(os_id) != macos ]]; then
      unreal_launcher "$engine"
      unreal_debugger
    fi
  elif [[ $(os_id) == macos ]]; then
    todo "install Unreal Engine 5.8 or newer in the Epic Games Launcher; unreal-project then sets up a project"
  else
    todo "get Unreal Engine: download the newest Linux zip from https://www.unrealengine.com/linux (an Epic account is free), then run unreal-install. Don't want it? dot modules off game-dev/unreal"
  fi
}

# unreal_engine: the engine's folder, the one Engine/ is in: $UNREAL_ENGINE, the one unreal-install unpacked, or the
# newest of the launcher's on macos
unreal_engine() {
  local dir
  if [[ -n ${UNREAL_ENGINE:-} ]]; then
    dir=$UNREAL_ENGINE
  elif [[ $(os_id) == macos ]]; then
    dir=$(printf '%s\n' "${UNREAL_LAUNCHER:-/Users/Shared/Epic Games}"/UE_* | sort -V | tail -n 1)
  else
    dir=$HOME/.local/opt/UnrealEngine
  fi
  [[ -f $dir/Engine/Build/Build.version ]] || return 1
  echo "$dir"
}

# unreal_version <engine>: as 5.9.0
unreal_version() { unreal_version_in "$1/Engine/Build/Build.version"; }

# unreal_version_in <file>: the version a Build.version has in it
unreal_version_in() {
  jq -er '[.MajorVersion, .MinorVersion, .PatchVersion] | if all(type == "number") then join(".") else empty end' \
    "$1" 2>/dev/null
}

# unreal_has_server <version>: epic's mcp server came with 5.8
unreal_has_server() { [[ $(printf '%s\n' 5.8 "$1" | sort -V | head -n 1) == 5.8 ]]; }

# unreal_unzip <option>...: unzip, where a warning about a zip it could read all the same isn't a failure
unreal_unzip() { unzip "$@" || (($? == 1)); }

# unreal_unpack <zip>: the engine in it as ~/.local/opt/UnrealEngine-<version>, with ~/.local/opt/UnrealEngine a link to
# it. it's unpacked beside that first, so one that's cut short is never taken for an engine. what would stop it is
# looked at before, as unpacking takes minutes
unreal_unpack() {
  local zip=$1 opt=$HOME/.local/opt link new need free entry version
  link=$opt/UnrealEngine new=$opt/UnrealEngine.new
  need=$(unreal_unzip -Zt "$zip" 2>/dev/null | sed -nE 's/^[0-9]+ files?, ([0-9]+) bytes uncompressed.*/\1/p') || need=""
  [[ -n $need ]] || die "$zip isn't a zip that can be read; download it again"
  entry=$(unreal_unzip -Z1 "$zip" '*Engine/Build/Build.version' 2>/dev/null | sed -n 1p) || entry=""
  if [[ -z $entry ]] || ! version=$(unreal_unzip -p "$zip" "$entry" 2>/dev/null | unreal_version_in /dev/stdin); then
    die "there's no unreal engine in $zip"
  fi
  if [[ -L $link && $(readlink "$link") != UnrealEngine-* && $(readlink "$link") != "$opt"/UnrealEngine-* ]]; then
    die "$link is a link of your own, to $(readlink "$link"), so it stays; move it aside to use the engine in the zip"
  elif [[ -e $link && ! -L $link ]]; then
    die "$link is a folder of your own, so it stays; move it aside to use the engine in the zip"
  fi
  if [[ -e $opt/UnrealEngine-$version ]]; then
    say "unreal engine $version is here already, so it's left as it is"
  else
    mkdir -p "$opt"
    rm -rf "$new"
    free=$(df --output=avail -B1 "$opt" | tail -n 1 | tr -dc 0-9)
    ((free > need)) || die "unreal engine needs $((need / 1000000000 + 1)) GB of free space in $opt, and there's $((free / 1000000000)) GB"
    say "unpacking $((need / 1000000000 + 1)) GB, which takes a few minutes"
    # shellcheck disable=SC2064 # the folder's name is put in now, as it's gone with this function
    trap "rm -rf $(printf %q "$new")" EXIT
    unreal_unzip -q "$zip" -d "$new" || die "couldn't unpack $zip; download it again"
    entry=$new/${entry%Engine/Build/Build.version}
    mv "${entry%/}" "$opt/UnrealEngine-$version"
  fi
  ln -sfn "UnrealEngine-$version" "$link"
}

# unreal_launcher <engine>: the editor in gnome's app grid, and .uproject files opening in it
unreal_launcher() {
  local share=${XDG_DATA_HOME:-$HOME/.local/share} entry mime icon from text
  entry=$share/applications/dotfiles.UnrealEditor.desktop
  mime=$share/mime/packages/dotfiles.UnrealEditor.xml
  icon=$share/icons/hicolor/256x256/apps/unreal-engine.png
  if [[ ! -f $icon ]]; then
    # the engine's own, wherever this release has it
    from=$(find "$1/Engine/Content" "$1/Engine/Source/Programs/UnrealVS" "$1/Engine/Source/Runtime/Launch/Resources" \
      \( -iname 'UE*Icon*.png' -o -iname 'UnrealEngine*.png' -o -path '*UnrealVS/Resources/Preview.png' \) -print -quit 2>/dev/null) || true
    if [[ -n $from ]]; then
      mkdir -p "${icon%/*}"
      cp -f "$from" "$icon"
      if have gtk-update-icon-cache; then gtk-update-icon-cache -qtf "$share/icons/hicolor" >/dev/null 2>&1 || true; fi
    fi
  fi
  text="[Desktop Entry]
Type=Application
Name=Unreal Engine
Comment=Make games and other 3D worlds
Exec=\"$1/Engine/Binaries/Linux/UnrealEditor\" %f
Icon=$([[ -f $icon ]] && echo unreal-engine || echo applications-games)
Categories=Development;IDE;
MimeType=application/x-unreal-project;
StartupWMClass=UnrealEditor
Terminal=false"
  [[ -f $mime && $(cat "$entry" 2>/dev/null) == "$text" ]] && return 0
  say "adding unreal engine to the app grid"
  mkdir -p "${entry%/*}" "${mime%/*}"
  printf '%s\n' "$text" >"$entry"
  cat >"$mime" <<'XML'
<?xml version="1.0" encoding="UTF-8"?>
<mime-info xmlns="http://www.freedesktop.org/standards/shared-mime-info">
  <mime-type type="application/x-unreal-project">
    <comment>Unreal Engine project</comment>
    <sub-class-of type="application/json"/>
    <glob pattern="*.uproject"/>
  </mime-type>
</mime-info>
XML
  if have update-desktop-database; then update-desktop-database -q "${entry%/*}" || true; fi
  if have update-mime-database; then update-mime-database "$share/mime" >/dev/null 2>&1 || true; fi
}

# unreal_project_file [path]: the .uproject at path, or that path is in: it, a parent, or its ./game
unreal_project_file() {
  local start=${1:-$PWD} dir file
  if [[ -f $start && $start == *.uproject ]]; then
    dir=$(cd "$(dirname "$start")" && pwd) || return 1
    echo "$dir/$(basename "$start")"
    return 0
  fi
  start=$(cd "$start" 2>/dev/null && pwd) || return 1
  dir=$start
  while :; do
    for file in "$dir"/*.uproject; do if [[ -f $file ]]; then echo "$file"; return 0; fi; done
    [[ $dir != / ]] || break
    dir=$(dirname "$dir")
  done
  for file in "$start"/game/*.uproject; do if [[ -f $file ]]; then echo "$file"; return 0; fi; done
  return 1
}

# unreal_write <file> <text>: puts the text in the file in one go, keeping who can read and write it and the line ends it
# has. where the file is a link, it's the one it leads to that changes. it fails where that's read-only
unreal_write() {
  local file text=${2//$'\r'/} end=$'\n'
  file=$(readlink -f "$1") || return 1
  [[ -w $file ]] || return 1
  if [[ $(head -n 1 "$file") == *$'\r' ]]; then text=${text//$'\n'/$'\r\n'} end=$'\r\n'; fi
  cp -p "$file" "$file.new" && printf '%s' "$text$end" >"$file.new" && mv -f "$file.new" "$file"
}

# unreal_plugins <.uproject>: epic's server, and the tools it serves, on in the project
unreal_plugins() {
  local new
  new=$(jq --tab '.Plugins = (reduce ("ModelContextProtocol", "AllToolsets") as $name (.Plugins // [];
    if any(.[]; .Name == $name) then map(if .Name == $name then .Enabled = true else . end)
    else . + [{Name: $name, Enabled: true}] end))' "$1" 2>/dev/null) || return 1
  [[ $(jq -S . <<<"$new") != "$(jq -S . "$1")" ]] || return 0
  say "turning on epic's mcp server in $(basename "$1")"
  unreal_write "$1" "$new" || die "$1 is read-only; check it out, or make it writable, then run unreal-project again"
}

# unreal_saved <project>: where the editor keeps this computer's own settings for a project, which git leaves out
unreal_saved() { echo "$1/Saved/Config/$([[ $(os_id) == macos ]] && echo Mac || echo Linux)Editor"; }

# unreal_ini <file> <section> <key> <value>: one setting in an .ini file, in place of any it had
unreal_ini() {
  local file=$1 new
  mkdir -p "${file%/*}"
  [[ -f $file ]] || : >"$file"
  if [[ $(head -c 2 "$file" | od -An -tx1 | tr -d ' \n') =~ ^(fffe|feff)$ ]]; then
    warn "$file is in UTF-16, so it's left as it is; set $3 to $4 in the editor"
    return 0
  fi
  new=$(awk -v section="[$2]" -v key="$3" -v value="$4" '
    function put() { print key "=" value; done = 1 }
    { line = $0; sub(/\r$/, "", line) }
    line ~ /^\[/ { if (mine && !done) put(); mine = (line == section); print; if (mine && !done) put(); next }
    mine && index(line, key "=") == 1 { next }
    { print }
    END { if (!done) { if (NR) print ""; print section; put() } }
  ' "$file")
  [[ ${new//$'\r'/} != "$(tr -d '\r' <"$file")" ]] || return 0
  unreal_write "$file" "$new" || warn "$file is read-only, so $3 isn't set in it"
}

# unreal_server <project>: the server starts with the editor and reports nothing to epic. an open editor writes its
# settings back when it quits, so this waits for it to be closed
unreal_server() {
  local saved
  saved=$(unreal_saved "$1")
  if pgrep -x UnrealEditor >/dev/null; then
    todo "close Unreal and run unreal-project again, so its MCP server starts with it"
    return 0
  fi
  say "setting epic's mcp server to start with the editor, without its usage reports"
  unreal_ini "$saved/EditorPerProjectUserSettings.ini" /Script/ModelContextProtocolEngine.ModelContextProtocolSettings bAutoStartServer True
  unreal_ini "$saved/Engine.ini" SystemSettings ModelContextProtocol.EnableAnalytics 0
}

# unreal_mcp <project>: the server in the project's .mcp.json, on the port it's set to, unless there's one already
unreal_mcp() {
  local file=$1/.mcp.json port new
  port=$(sed -nE 's/^ServerPortNumber=([0-9]+).*/\1/p' "$(unreal_saved "$1")/EditorPerProjectUserSettings.ini" 2>/dev/null | tail -n 1) || port=""
  [[ -s $file ]] || echo '{}' >"$file"
  if ! new=$(jq --arg url "http://127.0.0.1:${port:-8000}/mcp" '
    if (.mcpServers // {}) | has("unreal-mcp-proxy") then . else .mcpServers["unreal-mcp"] //= {type: "http", url: $url} end' "$file" 2>/dev/null); then
    warn "$file isn't valid json, so it's left as it is"
    return 0
  fi
  [[ $(jq -S . <<<"$new") != "$(jq -S . "$file")" ]] || return 0
  say "telling claude where the editor's mcp server is"
  unreal_write "$file" "$new" || warn "$file is read-only, so claude isn't told where the server is"
}

# unreal_unseen <project> <path>...: paths in the project that git on this computer leaves out, as they name folders
# that are only here
unreal_unseen() {
  local project=$1 exclude prefix path
  shift
  exclude=$(git -C "$project" rev-parse --git-path info/exclude 2>/dev/null) || return 0
  [[ $exclude == /* ]] || exclude=$project/$exclude
  prefix=$(git -C "$project" rev-parse --show-prefix)
  mkdir -p "${exclude%/*}"
  # a last line with no end would run into the first of these
  if [[ -s $exclude && -n $(tail -c 1 "$exclude") ]]; then echo >>"$exclude"; fi
  for path; do
    # git reads these as patterns, so what means something in one is marked as itself
    # shellcheck disable=SC2001 # a class of characters, each kept
    path=$(sed 's/[][\\*?]/\\&/g' <<<"/$prefix$path")
    grep -qxF -- "$path" "$exclude" 2>/dev/null || printf '%s\n' "$path" >>"$exclude"
  done
}

# unreal_skills <project>: the c++ skills, in this project alone: 31 more in every session would push others out of
# the list claude reads
unreal_skills() {
  local pack=${XDG_DATA_HOME:-$HOME/.local/share}/claude-skills/unreal-engine-skills skill link
  local -a links=()
  claude_skill_pack unreal-engine-skills https://github.com/quodsoler/unreal-engine-skills "$UNREAL_SKILLS"
  mkdir -p "$1/.claude/skills"
  for skill in "$pack"/skills/*/; do
    skill=${skill%/}
    link=$1/.claude/skills/${skill##*/}
    [[ -f $skill/SKILL.md ]] || continue
    if [[ -e $link || -L $link ]] && [[ $(readlink "$link") != "$pack"/* ]]; then
      warn "this project has a ${skill##*/} skill of its own, so that one is left out"
      continue
    fi
    ln -sfn "$skill" "$link"
    links+=(".claude/skills/${skill##*/}")
  done
  if ((${#links[@]})); then unreal_unseen "$1" "${links[@]}"; fi
}

# unreal_debugger: the debugger in the projects unreal writes for vs code: codelldb, as microsoft's isn't let into
# vscodium. it's a build setting of yours, so the editor's own refresh keeps to it. one you chose stays
unreal_debugger() {
  local file=${XDG_CONFIG_HOME:-$HOME/.config}/"Unreal Engine/UnrealBuildTool/BuildConfiguration.xml" text
  local setting='  <VSCodeProjectFileGenerator>
    <LinuxDebuggerType>lldb</LinuxDebuggerType>
  </VSCodeProjectFileGenerator>
'
  have codium || return 0
  if [[ ! -s $file ]]; then
    mkdir -p "${file%/*}"
    printf '%s\n' '<?xml version="1.0" encoding="utf-8" ?>' \
      '<Configuration xmlns="https://www.unrealengine.com/BuildConfiguration">' '</Configuration>' >"$file"
  fi
  text=$(<"$file")
  [[ $text != *"<LinuxDebuggerType>"* ]] || return 0
  if [[ $text != *"</Configuration>"* ]]; then
    warn "$file isn't as unreal writes it, so it's left as it is; set LinuxDebuggerType to lldb in it to debug in vscodium"
    return 0
  fi
  say "setting unreal's projects to debug in vscodium"
  unreal_write "$file" "${text%</Configuration>*}$setting</Configuration>" ||
    warn "$file is read-only, so unreal's projects won't debug in vscodium"
}

# unreal_workspace <engine> <.uproject>: the workspace unreal opens in vscodium, made as the editor makes it, with the
# project and the engine in it. only on linux does the editor look for vs code by a name that vscodium can have
# (fedora/home/unreal/.local/bin/code)
unreal_workspace() {
  local project name settings ignore="" had=0
  project=$(dirname "$2") name=$(basename "$2" .uproject)
  [[ -d $project/Source && $(os_id) != macos ]] && have codium || return 0
  unreal_debugger
  say "making the project's workspace for vscodium"
  # it writes over this one, which other programs read too
  if [[ -f $project/.ignore ]]; then had=1 ignore=$(<"$project/.ignore"); fi
  if ! quiet "$1/Engine/Build/BatchFiles/Linux/GenerateProjectFiles.sh" -VSCode "-project=$2" -game -rocket ||
    [[ ! -f $project/$name.code-workspace ]]; then
    warn "couldn't make the workspace; in Unreal, Tools > Refresh Visual Studio Code Project makes it too"
  fi
  if ((had)); then printf '%s\n' "$ignore" >"$project/.ignore"; fi
  settings=$project/.vscode/settings.json
  if [[ ! -e $settings ]]; then
    mkdir -p "${settings%/*}"
    # vscodium formats as it saves, and with no style of the project's own that's llvm's, over all of unreal's
    jq -n --arg types "$1/Engine/Extras/LLDBDataFormatters/UEDataFormatters_2ByteChars.py" \
      --argjson style "$([[ -e $project/.clang-format ]] && echo true || echo false)" '
      {"lldb.launch.initCommands": ["command script import \"\($types)\""]}
      + if $style then {} else {"[cpp]": {"editor.formatOnSave": false}} end' >"$settings"
    unreal_unseen "$project" .vscode/settings.json
  fi
  unreal_unseen "$project" "$name.code-workspace" .vscode/c_cpp_properties.json \
    .vscode/compileCommands_{Default,"$name"}{,.json}
  if ((!had)); then unreal_unseen "$project" .ignore; fi
}

# unreal_clangd <engine> <.uproject>: compile_commands.json, which neovim's and vscodium's c++ server reads
unreal_clangd() {
  local project name os=Linux
  project=$(dirname "$2") name=$(basename "$2" .uproject)
  [[ -d $project/Source ]] || return 0
  if [[ $(os_id) == macos ]]; then os=Mac; fi
  say "listing the project's c++ for neovim and vscodium, which can take some minutes"
  if quiet "$1/Engine/Build/BatchFiles/$os/Build.sh" -mode=GenerateClangDatabase "-project=$2" -game -engine \
    "${name}Editor" "$os" Development "-OutputDir=$project" && [[ -f $project/compile_commands.json ]]; then
    unreal_unseen "$project" compile_commands.json
  else
    warn "couldn't list the project's c++, so there's no completion in it yet; build the project once, then run unreal-project again"
  fi
}
