# tests/test_unreal.sh: unreal engine: the zip you downloaded unpacked and put among the apps, and a project set up
# for claude and neovim, with what was in it left as it was
# shellcheck shell=bash
# shellcheck disable=SC2016 # a stub's body is expanded when the stub runs
# shellcheck disable=SC2030,SC2031 # each case runs in a subshell of its own, on purpose
# shellcheck source=helpers.sh
source "$(dirname "$0")/helpers.sh"
stub pgrep 'exit 1'
stub update-desktop-database
stub update-mime-database
stub gtk-update-icon-cache

# engine <dir> <major> <minor> <patch>: what these dotfiles look at in an engine
engine() {
  mkdir -p "$1/Engine/Build/BatchFiles/Linux" "$1/Engine/Binaries/Linux" "$1/Engine/Content/Slate"
  printf '{"MajorVersion": %s, "MinorVersion": %s, "PatchVersion": %s}\n' "$2" "$3" "$4" >"$1/Engine/Build/Build.version"
  printf '#!/bin/sh\n' >"$1/Engine/Binaries/Linux/UnrealEditor"
  printf '#!/bin/bash\necho "Build.sh $*" >>"$T/calls"\nfor a; do [[ $a != -OutputDir=* ]] || echo "[]" >"${a#*=}/compile_commands.json"; done\n' >"$1/Engine/Build/BatchFiles/Linux/Build.sh"
  chmod +x "$1/Engine/Binaries/Linux/UnrealEditor" "$1/Engine/Build/BatchFiles/Linux/Build.sh"
}
install=$REPO/fedora/home/unreal/.local/bin/unreal-install
project=$REPO/home/unreal/.local/bin/unreal-project
opt=$HOME/.local/opt
export DOT_OS=fedora

# no engine: what to do, and nothing else
(
  load fedora
  unreal_install >/dev/null
  [[ ${TODOS[*]} == *unrealengine.com/linux*unreal-install* ]] || fail "where to get it: ${TODOS[*]}"
)
(
  load macos
  unreal_install >/dev/null
  [[ ${TODOS[*]} == *"Epic Games Launcher"* ]] || fail "on a mac, the launcher: ${TODOS[*]}"
)

# unpacking
out=$("$install" 2>&1) && fail "no zip to be found"
[[ $out == *unrealengine.com/linux* ]] || fail "it says where to get one: $out"
mkdir -p "$HOME/Downloads" "$T/zip"
echo no >"$HOME/Downloads/Linux_Unreal_Engine_5.0.0.zip"
out=$("$install" 2>&1) && fail "a zip that isn't one"
no "and nothing is left of it" test -e "$opt/UnrealEngine"
rm "$HOME/Downloads/"*
engine "$T/zip" 5 9 0
(cd "$T/zip" && python3 -c 'import shutil,sys; shutil.make_archive(sys.argv[1], "zip", ".")' "$HOME/Downloads/Linux_Unreal_Engine_5.9.0")
out=$(stub df 'printf "Avail\n1\n"'; "$install" 2>&1) && fail "a full disk"
[[ $out == *"free space"* ]] || fail "it says so: $out"
rm "$T/bin/df"
"$install" >/dev/null
eq "unpacked by its version" "UnrealEngine-5.9.0" "$(readlink "$opt/UnrealEngine")"
ok "the editor runs" test -x "$opt/UnrealEngine/Engine/Binaries/Linux/UnrealEditor"
entry=$HOME/.local/share/applications/dotfiles.UnrealEditor.desktop
ok "it's among the apps" grep -qxF "Exec=\"$opt/UnrealEngine/Engine/Binaries/Linux/UnrealEditor\" %f" "$entry"
ok "and opens its projects" grep -q 'application/x-unreal-project' "$entry"
ok "which have a type" grep -qF '*.uproject' "$HOME/.local/share/mime/packages/dotfiles.UnrealEditor.xml"
ok "the zip is yours to delete" test -f "$HOME/Downloads/Linux_Unreal_Engine_5.9.0.zip"
echo mine >"$opt/UnrealEngine/mine"
"$install" >/dev/null 2>&1
ok "the same one again is left alone" test -f "$opt/UnrealEngine/mine"
(load fedora; unreal_install >/dev/null; eq "with an engine there's nothing to say" "" "${TODOS[*]:-}")

# a project
game=$HOME/My\ Game
mkdir -p "$game/Source/MyGame" "$game/.claude/skills"
printf '{\n\t"FileVersion": 3,\n\t"EngineAssociation": "5.9",\n\t"Plugins": [{"Name": "ModelContextProtocol", "Enabled": false}, {"Name": "Mine", "Enabled": true}]\n}\n' >"$game/MyGame.uproject"
echo '{"mcpServers": {"mine": {"command": "x"}}}' >"$game/.mcp.json"
git -C "$game" init -q
saved="$game/Saved/Config/LinuxEditor"
mkdir -p "$saved"
printf '[/Script/UnrealEd.EditorPerProjectUserSettings]\nbMine=True\n\n[/Script/ModelContextProtocolEngine.ModelContextProtocolSettings]\nbAutoStartServer=False\nServerPortNumber=8100\n' >"$saved/EditorPerProjectUserSettings.ini"
pack=$HOME/.local/share/claude-skills/unreal-engine-skills
mkdir -p "$pack/skills/ue-one" "$pack/skills/ue-two"
echo one >"$pack/skills/ue-one/SKILL.md"
echo two >"$pack/skills/ue-two/SKILL.md"
git -C "$pack" init -q
commit=$(load fedora; echo "$UNREAL_SKILLS")
# the pack is at its commit already, so nothing is fetched
real_git=$(command -v git)
stub git "if [[ \"\$*\" == \"-C $pack rev-parse HEAD\" ]]; then echo $commit; else exec $real_git \"\$@\"; fi"
setup() { (cd "$game/Source" && "$project" 2>&1); }
setup >/dev/null
plugin() { jq -r --arg n "$1" '.Plugins[] | select(.Name == $n).Enabled' "$game/MyGame.uproject"; }
eq "epic's server is on" true "$(plugin ModelContextProtocol)"
eq "and its tools" true "$(plugin AllToolsets)"
eq "your plugins stay" true "$(plugin Mine)"
eq "each once" 3 "$(jq '.Plugins | length' "$game/MyGame.uproject")"
ini=$(cat "$saved/EditorPerProjectUserSettings.ini")
[[ $ini == *bMine=True*bAutoStartServer=True* && $ini != *bAutoStartServer=False* ]] || fail "the server starts with the editor: $ini"
ok "no usage reports" grep -qx 'ModelContextProtocol.EnableAnalytics=0' "$saved/Engine.ini"
eq "claude finds it, on the port you chose" http://127.0.0.1:8100/mcp "$(jq -r '.mcpServers["unreal-mcp"].url' "$game/.mcp.json")"
eq "your server stays" x "$(jq -r .mcpServers.mine.command "$game/.mcp.json")"
eq "the skills are in this project" "$pack/skills/ue-one" "$(readlink "$game/.claude/skills/ue-one")"
no "and not everywhere" test -e "$HOME/.claude/skills/ue-one"
eq "git doesn't see them" "" "$(git -C "$game" status --porcelain --untracked-files=all | grep -E 'ue-|compile_commands' || true)"
called "Build.sh -mode=GenerateClangDatabase -project=$game/MyGame.uproject"
ok "neovim has its c++ list" test -f "$game/compile_commands.json"
before=$(cat "$game/MyGame.uproject" "$game/.mcp.json" "$saved"/*.ini "$game/.git/info/exclude" | cksum)
setup >/dev/null
eq "a second run changes nothing" "$before" "$(cat "$game/MyGame.uproject" "$game/.mcp.json" "$saved"/*.ini "$game/.git/info/exclude" | cksum)"

# a project with no servers yet, which is most of them, and one on epic's proxy
rm "$game/.mcp.json"
setup >/dev/null
eq "its first server" http://127.0.0.1:8100/mcp "$(jq -r '.mcpServers["unreal-mcp"].url' "$game/.mcp.json")"
echo '{"mcpServers": {"unreal-mcp-proxy": {"command": "p"}}}' >"$game/.mcp.json"
setup >/dev/null
eq "the proxy is enough" unreal-mcp-proxy "$(jq -r '.mcpServers | keys | join(" ")' "$game/.mcp.json")"

# a skill of your own by that name stays
rm "$game/.claude/skills/ue-two"
mkdir "$game/.claude/skills/ue-two"
echo mine >"$game/.claude/skills/ue-two/SKILL.md"
setup >/dev/null
eq "yours" mine "$(cat "$game/.claude/skills/ue-two/SKILL.md")"

# an open editor writes its settings back when it quits, so they wait
stub pgrep 'exit 0'
sed -i 's/bAutoStartServer=True/bAutoStartServer=False/' "$saved/EditorPerProjectUserSettings.ini"
out=$(setup)
[[ $out == *"close Unreal"* ]] || fail "an open editor: $out"
ok "left alone" grep -q 'bAutoStartServer=False' "$saved/EditorPerProjectUserSettings.ini"
stub pgrep 'exit 1'

# what it can't do, it says
(cd "$T" && "$project" >/dev/null 2>&1) && fail "no project"
cp "$game/MyGame.uproject" "$T/good"
echo '{"broken' >"$game/MyGame.uproject"
setup >/dev/null && fail "a project file that isn't json"
eq "which stays as it is" '{"broken' "$(cat "$game/MyGame.uproject")"
cp "$T/good" "$game/MyGame.uproject"
engine "$T/old" 5 7 4
out=$(UNREAL_ENGINE=$T/old setup) && fail "an engine from before the server"
[[ $out == *5.8* ]] || fail "it says which it needs: $out"
# blueprints alone have no c++ to list
rm -rf "$game/Source/MyGame" "$game/compile_commands.json"
rmdir "$game/Source"
: >"$T/calls"
(cd "$game" && "$project" >/dev/null 2>&1)
not_called "Build.sh"
