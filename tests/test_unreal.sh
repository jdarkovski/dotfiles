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
  cat >"$1/Engine/Build/BatchFiles/Linux/GenerateProjectFiles.sh" <<'GEN'
#!/bin/bash
echo "GenerateProjectFiles.sh $*" >>"$T/calls"
for a; do [[ $a != -project=* ]] || project=${a#*=}; done
dir=$(dirname "$project")
mkdir -p "$dir/.vscode/compileCommands_Default"
echo '{}' | tee "${project%.uproject}.code-workspace" "$dir/.vscode/c_cpp_properties.json" >"$dir/.vscode/compileCommands_Default/x.rsp"
echo /Content >"$dir/.ignore"
GEN
  chmod +x "$1/Engine/Build/BatchFiles/Linux/GenerateProjectFiles.sh" "$1/Engine/Binaries/Linux/UnrealEditor" "$1/Engine/Build/BatchFiles/Linux/Build.sh"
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
[[ $out == *"download it again"* ]] || fail "it says so: $out"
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
stub df 'printf "Avail\n1\n"'
"$install" >/dev/null 2>&1 || fail "the same one again needs no space"
rm "$T/bin/df"
ok "the same one again is left alone" test -f "$opt/UnrealEngine/mine"
# a zip unzip has something to say about, and can still read
engine "$T/zip" 5 9 1
(cd "$T/zip" && python3 -c 'import shutil,sys; shutil.make_archive(sys.argv[1], "zip", ".")' "$T/next")
cat <(echo junk) "$T/next.zip" >"$HOME/Downloads/Linux_Unreal_Engine_5.9.1.zip"
"$install" >/dev/null 2>&1 || fail "a zip with a warning"
eq "the newer one is the one used" "UnrealEngine-5.9.1" "$(readlink "$opt/UnrealEngine")"
# an engine you built yourself and linked there
engine "$T/zip" 5 9 2
(cd "$T/zip" && python3 -c 'import shutil,sys; shutil.make_archive(sys.argv[1], "zip", ".")' "$HOME/Downloads/Linux_Unreal_Engine_5.9.2")
engine "$T/source" 5 9 0
ln -sfn "$T/source" "$opt/UnrealEngine"
out=$("$install" 2>&1) && fail "a link of your own"
eq "it stays" "$T/source" "$(readlink "$opt/UnrealEngine")"
no "and nothing was unpacked" test -e "$opt/UnrealEngine-5.9.2"
ln -sfn UnrealEngine-5.9.0 "$opt/UnrealEngine"
# cut short while unpacking
stub unzip '[[ $1 != -q ]] || { mkdir -p "$4/Engine"; kill -INT $PPID $$; sleep 1; }; exec /usr/bin/unzip "$@"'
"$install" >/dev/null 2>&1 && fail "cut short"
no "leaves nothing half done" test -e "$opt/UnrealEngine.new"
rm "$T/bin/unzip"
# its own icon, though one of the folders it may be in isn't there
mkdir -p "$opt/UnrealEngine/Engine/Source/Runtime/Launch/Resources"
echo png >"$opt/UnrealEngine/Engine/Source/Runtime/Launch/Resources/UE_Icon.png"
(load fedora; unreal_install >/dev/null)
ok "the editor has its icon" grep -qx 'Icon=unreal-engine' "$entry"
(load fedora; unreal_install >/dev/null; eq "with an engine there's nothing to say" "" "${TODOS[*]:-}")

# vscodium, by the one name unreal looks for, as it looks for it; vs code itself goes before it where it's there
stub codium 'echo "codium $*" >>"$T/calls"'
mkdir -p "$T/only" "$T/real"
ln -s "$REPO/fedora/home/unreal/.local/bin/code" "$T/only/code"
found=$(PATH=$T/only:$PATH /usr/bin/env bash -c "type -p code")
eq "unreal finds it" "$T/only/code" "$found"
PATH=$T/only:$PATH "$found" "/a b/Game.code-workspace" -g "/a b/x.cpp:3:1"
called "codium /a b/Game.code-workspace -g /a b/x.cpp:3:1"
printf '#!/bin/sh\necho "vs code $*" >>"$T/calls"\n' >"$T/real/code"
chmod +x "$T/real/code"
PATH=$T/only:$PATH:$T/real "$found" here
called "vs code here"

# a project
game=$HOME/My\ Game
mkdir -p "$game/Source/MyGame" "$game/.claude/skills"
printf '{\n\t"FileVersion": 3,\n\t"EngineAssociation": "5.9",\n\t"Plugins": [{"Name": "ModelContextProtocol", "Enabled": false}, {"Name": "Mine", "Enabled": true}]\n}\n' >"$game/MyGame.uproject"
echo '{"mcpServers": {"mine": {"command": "x"}}}' >"$game/.mcp.json"
git -C "$game" init -q
printf '*.secret' >"$game/.git/info/exclude"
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
ok "what you hid stays hidden" grep -qx '\*.secret' "$game/.git/info/exclude"
called "Build.sh -mode=GenerateClangDatabase -project=$game/MyGame.uproject"
ok "neovim has its c++ list" test -f "$game/compile_commands.json"
called "GenerateProjectFiles.sh -VSCode -project=$game/MyGame.uproject -game -rocket"
ok "the workspace unreal opens" test -f "$game/MyGame.code-workspace"
no "nor does git see what it's made of" grep -qE 'vscode|workspace|\.ignore' <<<"$(git -C "$game" status --porcelain --untracked-files=all)"
xml="$HOME/.config/Unreal Engine/UnrealBuildTool/BuildConfiguration.xml"
ok "with the debugger vscodium has" grep -q '<LinuxDebuggerType>lldb</LinuxDebuggerType>' "$xml"
ok "which can read unreal's types" grep -q 'UEDataFormatters_2ByteChars.py' "$game/.vscode/settings.json"
eq "and c++ isn't put in another style as you save" false "$(jq '."[cpp]"."editor.formatOnSave"' "$game/.vscode/settings.json")"
before=$(cat "$game/MyGame.uproject" "$game/.mcp.json" "$saved"/*.ini "$game/.git/info/exclude" "$xml" | cksum)
echo '{"mine": 1}' >"$game/.vscode/settings.json"
echo mine >"$game/.ignore"
setup >/dev/null
eq "your settings stay" '{"mine": 1}' "$(cat "$game/.vscode/settings.json")"
eq "and your .ignore" mine "$(cat "$game/.ignore")"
# build settings of your own get the debugger added, and one you chose stays
printf '<Configuration xmlns="u">\n  <A><B>1</B></A>\n</Configuration>\n' >"$xml"
setup >/dev/null
ok "yours" grep -q '<A><B>1</B></A>' "$xml"
eq "with it inside" "</Configuration>" "$(tail -n 1 "$xml")"
ok "once" test "$(grep -c LinuxDebuggerType "$xml")" = 1
printf '<Configuration xmlns="u"><V><LinuxDebuggerType>gdb</LinuxDebuggerType></V></Configuration>\n' >"$xml"
setup >/dev/null
no "your choice" grep -q lldb "$xml"
rm "$xml"
setup >/dev/null
eq "a second run changes nothing" "$before" "$(cat "$game/MyGame.uproject" "$game/.mcp.json" "$saved"/*.ini "$game/.git/info/exclude" "$xml" | cksum)"
# a project with a style of its own is saved in it
rm "$game/.vscode/settings.json"
echo 'BasedOnStyle: LLVM' >"$game/.clang-format"
setup >/dev/null
eq "its own" null "$(jq '."[cpp]"' "$game/.vscode/settings.json")"
rm "$game/.clang-format"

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

# and so does a link of your own
rm -r "$game/.claude/skills/ue-two"
mkdir "$T/team"
ln -s "$T/team" "$game/.claude/skills/ue-two"
setup >/dev/null
eq "your link" "$T/team" "$(readlink "$game/.claude/skills/ue-two")"

# files that are links, read-only, or have windows's line ends
cp "$game/MyGame.uproject" "$T/good"
echo '{}' >"$T/shared.json"
ln -sf "$T/shared.json" "$game/.mcp.json"
printf '{\r\n\t"FileVersion": 3\r\n}\r\n' >"$game/MyGame.uproject"
chmod 664 "$game/MyGame.uproject"
setup >/dev/null
eq "a link stays one" "$T/shared.json" "$(readlink "$game/.mcp.json")"
eq "and its file has the server" http "$(jq -r '.mcpServers["unreal-mcp"].type' "$T/shared.json")"
eq "line ends stay" "$(wc -l <"$game/MyGame.uproject")" "$(grep -c $'\r$' "$game/MyGame.uproject")"
ok "and so does who can write" test -n "$(find "$game/MyGame.uproject" -perm 664)"
echo '{"FileVersion": 3}' >"$game/MyGame.uproject"
chmod 444 "$game/MyGame.uproject"
out=$(setup) && fail "a read-only project"
[[ $out == *read-only* ]] || fail "it says so: $out"
eq "which stays as it is" '{"FileVersion": 3}' "$(cat "$game/MyGame.uproject")"
chmod 644 "$game/MyGame.uproject"
cp "$T/good" "$game/MyGame.uproject"

# the project you name, where a folder has two; a folder whose name git reads as a pattern
two="$HOME/Two [old]"
mkdir -p "$two"
echo '{}' >"$two/A.uproject"
echo '{}' >"$two/B.uproject"
git -C "$two" init -q
out=$("$project" "$two/B.uproject" 2>&1)
[[ $out == *"B is set up"* ]] || fail "B: $out"
eq "not the other" '{}' "$(cat "$two/A.uproject")"
mkdir -p "$two/sub [1]"
echo '{}' >"$two/sub [1]/C.uproject"
"$project" "$two/sub [1]" >/dev/null 2>&1
eq "git doesn't see them there either" "" "$(git -C "$two" status --porcelain --untracked-files=all | grep ue- || true)"
out=$("$project" "$T/nowhere" 2>&1) && fail "nowhere"
[[ $out == *"at $T/nowhere" ]] || fail "said once: $out"

# settings in utf-16 can't be added to
cp "$saved/EditorPerProjectUserSettings.ini" "$T/ini"
printf '\xff\xfe[\0A\0]\0' >"$saved/EditorPerProjectUserSettings.ini"
before=$(cksum <"$saved/EditorPerProjectUserSettings.ini")
out=$(setup)
eq "left as they are" "$before" "$(cksum <"$saved/EditorPerProjectUserSettings.ini")"
[[ $out == *UTF-16* ]] || fail "it says so: $out"
cp "$T/ini" "$saved/EditorPerProjectUserSettings.ini"

# claude's module off: nothing of claude's
mkdir -p "$HOME/.config/dotfiles"
echo game-dev/unreal >"$HOME/.config/dotfiles/modules"
out=$("$project" "$two/A.uproject" 2>&1)
[[ $out == *"A is set up"* && $out != *laude* ]] || fail "without claude: $out"
rm "$HOME/.config/dotfiles/modules"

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
not_called "GenerateProjectFiles.sh"
