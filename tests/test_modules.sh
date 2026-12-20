# tests/test_modules.sh: the modules: the lists without what's off, what each brings and needs, what's noted as
# installed, and what turning one off takes out
# shellcheck shell=bash
# shellcheck disable=SC2016 # a stub's body is expanded when the stub runs
# shellcheck disable=SC2329,SC2034 # the code under test calls and reads them
# shellcheck disable=SC2030,SC2031 # each case runs in a subshell of its own, on purpose
# shellcheck source=helpers.sh
source "$(dirname "$0")/helpers.sh"

on() {
  mkdir -p "$HOME/.config/dotfiles"
  printf '%s\n' "$@" >"$HOME/.config/dotfiles/modules"
}
words() { paste -sd' ' -; }
tops() { grep -v / | words; }
all="look programming game-dev gaming creative claude local-ai social"

# lists: an item is there while any of its modules is on
cat >"$T/items" <<'LIST'
always
name@market   # no tag: the @ is part of the name
game @gaming
part @gaming/steam
blender @game-dev @creative  # shared
two words @social
light @!programming
LIST
(
  load fedora
  eq "all of them, with no choice made" "$all" "$(modules_on | tops)"
  eq "every item then" "always name@market game part blender two words" "$(list "$T/items" | words)"
  on creative
  eq "the ones that are on" "always name@market blender light" "$(list "$T/items" | words)"
  eq "and the others" "game part two words" "$(list_off "$T/items" | words)"
  eq "one module's" "blender" "$(list_of game-dev "$T/items" | words)"
  eq "one part's" "part" "$(list_of gaming/steam "$T/items" | words)"
  on gaming/lutris
  eq "a part brings its module's, and not another part's" "always name@market game light" "$(list "$T/items" | words)"
  on gaming/steam
  eq "its own" "always name@market game part light" "$(list "$T/items" | words)"
  on
  eq "essentials alone" "always name@market light" "$(list "$T/items" | words)"
  ok "a module that's on" module_on "$(on gaming; echo gaming)"
  no "and one that isn't" module_on social
)
(load ubuntu && on gaming && eq "a server has no modules" "always name@market game part blender two words" "$(list "$T/items" | words)")

# every tag in every list names a module, and every module has what the window and the terminal show
tags=$(sed 's/#.*//' "$REPO"/{shared,fedora,macos}/*.txt | grep -oE '[[:space:]]@!?[a-z][a-z/-]*([[:space:]]|$)' | tr -d ' @!' | sort -u)
(
  load fedora
  # some parts are there on one os alone
  ids=$(module_list; DOT_OS=macos module_list)
  for tag in $tags; do
    ok "$tag is a module" grep -qxF "$tag" <<<"$ids"
    eq "$tag, which has parts, is tagged by them" "" "$(module_parts "$tag" | words)"
  done
  for id in $(module_list); do
    ok "$id says what it is" test -n "$(module_field "$id" what)"
    eq "$id is there once" 1 "$(module_list | awk -F/ -v id="${id#*/}" '$NF == id' | wc -l | tr -d ' ')"
    if [[ $id == */* ]]; then ok "$id is in a module" grep -qxF "${id%/*}" <<<"$(module_list)"; fi
    for need in $(module_field "$id" needs); do
      ok "$id needs a module" grep -qxF "$need" <<<"$(module_list)"
      eq "$id needs one part of $need, not all" "" "$(module_parts "$need" | words)"
    done
  done
  DOT_OS=fedora
  on
  for d in "$REPO"/fedora/home/*/ "$REPO"/home/*/; do ok "$d has files" test -n "$(ls -A "$d")"; done
  essentials=$(list "$REPO/fedora/packages.txt")
  for pkg in zsh ghostty neovim git gcc mise jq stow; do ok "$pkg is an essential" grep -qxF "$pkg" <<<"$essentials"; done
  for pkg in steam codium unityhub blender; do no "$pkg isn't" grep -qxF "$pkg" <<<"$essentials"; done
  settings=$(list "$REPO/fedora/gsettings.txt")
  no "without the look, the dark style stays out" grep -q color-scheme <<<"$settings"
  ok "and what isn't looks stays in" grep -q enable-hot-corners <<<"$settings"
)

# what needs what
(
  load fedora
  eq "rattle brings claude, and that the languages" "programming programming/languages claude rattle" "$(modules_with rattle | words)"
  eq "a part brings its module, and what that needs" "programming programming/languages game-dev game-dev/godot" "$(modules_with game-dev/godot | words)"
  eq "a module alone is all of it" "social social/discord social/spotify social/obsidian" "$(modules_with social | words)"
  eq "and with a part, that part" "social social/spotify" "$(modules_with social social/spotify | words)"
  ok "rattle can be picked on fedora" grep -qx rattle <<<"$(module_list)"
  no "and isn't there on a mac" grep -qx rattle <<<"$(DOT_OS=macos module_list)"
  no "nor is lutris" grep -qx gaming/lutris <<<"$(DOT_OS=macos module_list)"
  eq "the mac has the rest" "$all" "$(DOT_OS=macos module_list | tops)"
  eq "minus" "a c" "$(modules_minus "a b c" b d | words)"
  everything=$(module_list | words)
  left=" $(modules_without "$everything" programming/languages | words) "
  for id in game-dev game-dev/godot claude rattle programming/languages; do no "$id needs the languages" test "${left/ $id /}" != "$left"; done
  for id in programming programming/vscodium creative/blender; do ok "$id doesn't" test "${left/ $id /}" != "$left"; done
  eq "all of a module off" "look" "$(modules_without "look social social/discord social/spotify" social | words)"
  eq "one part off" "social social/discord" "$(modules_without "social social/discord social/spotify" social/spotify | words)"
  eq "the last part off takes the module" "look" "$(modules_without "look social social/discord" social/discord | words)"
)

# what's saved: a whole module is one line, so a part that's added later is on, and some of its parts are theirs
saved() { sed '/^#/d' "$HOME/.config/dotfiles/modules" | words; }
(
  load fedora
  on social
  eq "a choice from before parts is all of it" "social social/discord social/spotify social/obsidian" "$(modules_on | words)"
  eq "so nothing goes" "" "$(modules_removals)"
  on social/discord
  eq "one part" "social social/discord" "$(modules_on | words)"
  ok "the module is on" module_on social
  no "another part isn't" module_on social/spotify
  # shellcheck disable=SC2046 # the ids are words
  modules_save $(modules_on)
  eq "one part saved" "social/discord" "$(saved)"
  modules_save social social/discord social/spotify social/obsidian
  eq "all of them saved" "social" "$(saved)"
  modules_save look
  eq "a module without parts" "look" "$(saved)"
  on gaming/lutris social/nonsense
  eq "a part this os doesn't have is off" "" "$(DOT_OS=macos modules_on | words)"
)

# what a person is told: a module for all its parts, and else the parts
(
  load fedora
  eq "a new part" "social/spotify" "$(modules_said on social/spotify | words)"
  eq "the first of some" "social/spotify" "$(modules_said on social social/spotify | words)"
  eq "all of it" "social" "$(modules_said on social social/discord social/spotify social/obsidian | words)"
  eq "the last part off" "social" "$(modules_said off social social/discord | words)"
  eq "one off" "social/discord" "$(modules_said off social/discord | words)"
  eq "by name" "Discord and Desktop look" "$(module_names social/discord look)"
  MODULES_ADDED=" social/spotify " MODULES_REMOVED=" "
  ok "a module has changed with its part" module_changed social
  ok "the part has" module_changed social/spotify
  no "another hasn't" module_changed social/discord
)

# what one part of game dev brings, and what it doesn't
(
  load fedora
  on claude programming/languages game-dev/godot
  brings=$(module_items list | tr '\t' ' ')
  for item in "plugin godot@dotfiles" "plugin godot-prompter@skillsmith" "server godot-mcp-toolkit" "tool godot" "extension geequlim.godot-tools" "tool rust"; do
    ok "$item comes with godot" grep -qxF "$item" <<<"$brings"
  done
  for item in "plugin unity@claude-plugins-official" "server unity" "tool unity-cli" "rpm unityhub" "server brp" "rpm alsa-lib-devel" "rpm blender" "server blender" "rpm Blockbench" "rpm codium" "rpm chromium"; do
    no "$item doesn't" grep -qxF "$item" <<<"$brings"
  done
  mapfile -t there < <(packages "$REPO/home")
  for d in godot mise-languages; do ok "$d is linked" grep -qx "$d" < <(printf '%s\n' "${there[@]}"); done
  for d in unity vscodium nvim-light; do no "$d isn't" grep -qx "$d" < <(printf '%s\n' "${there[@]}"); done
  # what two parts share stays while either is on
  on gaming/lutris
  ok "gamemode stays" grep -qx gamemode < <(list "$REPO/fedora/packages.txt")
  on gaming/heroic
  no "and goes with both" grep -qx gamemode < <(list "$REPO/fedora/packages.txt")
)

# the home folder: a module's links come and go with it, and a file moved aside for one comes back
(
  load fedora
  mkdir -p "$HOME/.config/gtk-4.0"
  echo mine >"$HOME/.config/gtk-4.0/gtk.css"
  on look programming
  link_home >/dev/null
  ok "the look's css" test -L "$HOME/.config/gtk-4.0/gtk.css"
  ok "the languages" test -L "$HOME/.config/mise/conf.d/languages.toml"
  no "no godot helpers" test -e "$HOME/.local/bin/godot-run"
  no "neovim isn't the light one" test -e "$HOME/.config/nvim/lua/machine.lua"
  on game-dev
  link_home >/dev/null
  eq "your css is back" mine "$(cat "$HOME/.config/gtk-4.0/gtk.css")"
  no "no languages" test -e "$HOME/.config/mise/conf.d/languages.toml"
  ok "sesh still" test -L "$HOME/.config/mise/config.toml"
  ok "godot's helpers" test -L "$HOME/.local/bin/godot-run"
  ok "the light neovim" grep -q 'server = true' "$HOME/.config/nvim/lua/machine.lua"
  unlink_home
)
rm -rf "$HOME/.config" "$HOME/.local"

# the first time: a new computer with nobody to ask has everything; one from before modules too, and what's
# there is noted as installed
(
  load fedora
  tty_ok() { return 1; }
  modules_first ask
  eq "everything" "$all" "$(modules_on | tops)"
  no "nothing noted" test -e "$INSTALLED"
)
rm -rf "$HOME/.config"
stub rpm '[[ "$*" == "-q --quiet steam" || "$*" == "-q --quiet gamescope" || "$*" == "-q --quiet zsh" ]]'
stub flatpak '[[ "$*" == "info --user com.spotify.Client" || $1 != info ]]'
stub codium 'echo kleber-swf.unity-code-snippets'
# dnf: what needs a package is in $T/needs, "<package> <needer>" a line; everything named there but "between" was
# asked for by someone; $T/broken makes every answer fail
stub dnf '[[ ! -e $T/broken ]] || exit 1
case $* in
  *--userinstalled*) echo zsh; cut -d" " -f2 "$T/needs" | grep -vx between ;;
  *--whatrequires*) while (($#)) && [[ $1 != --whatrequires ]]; do shift; done; awk -v p="$2" "\$1 == p { print \$2 }" "$T/needs" ;;
  *reason*) cat "$T/reasons" ;;
esac
exit 0'
: >"$T/needs"
: >"$T/reasons"
stub claude '[[ "$*" == "plugin list --json" ]] && echo "[{\"id\":\"godot@dotfiles\",\"scope\":\"user\"}]"; exit 0'
echo '{"mcpServers":{"brp":{}}}' >"$HOME/.claude.json"
(
  load fedora
  mkdir -p "$HOME/.local/bin"
  ln -s "$REPO/bin/dot" "$HOME/.local/bin/dot"
  mkdir -p "$HOME/.local/share/gnome-shell/extensions/blur-my-shell@aunetx"
  echo '{"name":"Blur my Shell"}' >"$HOME/.local/share/gnome-shell/extensions/blur-my-shell@aunetx/metadata.json"
  (link_home() { echo linked; }; eq "only the answer is on stdout" "" "$(modules_first ask 2>/dev/null)")
  rm "$(modules_file)"
  modules_first ask 2>/dev/null
  ok "the languages are linked at once" test -L "$HOME/.config/mise/conf.d/languages.toml"
  eq "nothing changes" "$all" "$(modules_on | tops)"
  for item in "rpm steam" "rpm zsh" "flatpak com.spotify.Client" "extension kleber-swf.unity-code-snippets" "plugin godot@dotfiles" "server brp" "gnome blur-my-shell@aunetx"; do
    ok "$item is noted" installed_by_us "${item% *}" "${item#* }"
  done
  no "what isn't there isn't" installed_by_us rpm lutris
  eq "with everything on, nothing goes" "" "$(modules_removals)"
  eq "what would go without gaming" '{"on":["look","programming","programming/languages","programming/vscodium","programming/chromium"],"added":[],"removed":["game-dev","gaming","creative","claude","local-ai","social"],"uninstalled":["Claude plugin godot","Claude server brp","com.spotify.Client","gamescope","steam","VSCodium extension kleber-swf.unity-code-snippets"]}' \
    "$(modules_plan look programming)"
  eq "and nothing has changed yet" "$all" "$(modules_on | tops)"
  eq "the look names its extension" '["GNOME extension Blur my Shell"]' "$(modules_plan programming game-dev gaming creative claude local-ai social | jq -c .uninstalled)"
  # what stays isn't in the list: something you installed needs it, or dnf has no answer
  echo "steam needy" >"$T/needs"
  eq "steam is needed, so it isn't named" '["com.spotify.Client","gamescope"]' "$(modules_plan look programming game-dev creative claude local-ai | jq -c .uninstalled)"
  : >"$T/needs"
  : >"$T/broken"
  eq "no answer, no packages" '["com.spotify.Client"]' "$(modules_plan look programming game-dev creative claude local-ai 2>/dev/null | jq -c .uninstalled)"
  rm "$T/broken"
)

# only what install put in goes, and only what nothing else needs
(
  load fedora
  installed_forget rpm gamescope
  mapfile -t MODULES_WANT < <(modules_with look programming game-dev creative claude local-ai)
  modules_switch
  eq "what goes" "flatpak com.spotify.Client|rpm steam" "$(modules_removals | sort | tr '\t\n' ' |' | sed 's/|$//')"
  printf 'steam between\nsteam needy\n' >"$T/needs"
  modules_remove >/dev/null 2>&1
  called "flatpak uninstall --user -y --noninteractive com.spotify.Client"
  not_called "dnf remove"
  ok "steam is needed, so it's still noted" installed_by_us rpm steam
  no "spotify isn't noted now" installed_by_us flatpak com.spotify.Client
  # every other answer comes, and the one about steam doesn't
  (module_rpm_needers() { return 1; }; modules_remove >/dev/null 2>&1)
  not_called "dnf remove"
  # what only came along goes, but first what the lists want is marked, as dnf would clean it up too
  echo "steam between" >"$T/needs"
  printf 'git\tDependency\njq\tWeak Dependency\nzsh\tUser\nsteam-helper\tDependency\n' >"$T/reasons"
  (sudo() { return 1; }; as_root() { return 1; }; modules_remove >/dev/null 2>&1)
  not_called "dnf remove"
  modules_remove >/dev/null 2>&1
  called "sudo dnf mark -y user git jq"
  no "a package in no list isn't marked" grep -q "mark.*steam-helper" "$T/calls"
  called "sudo dnf remove -y steam"
  no "steam isn't either" installed_by_us rpm steam
)

# dot modules: the steps a change runs, the choice saved between undoing and uninstalling, and a no that stops it
change() (
  load fedora
  keep_sudo() { :; }
  open_apps_ask() { :; }
  for f in modules_before modules_remove modules_system apps_modules link_home modules_after toolchains_install \
    neovim_install vscodium_install godot_install unity_install unreal_install claude_install gnome_look_install \
    gnome_dev_install gaming_install llm_install rattle_install; do
    eval "$f() { echo $f; }"
  done
  eval "real_$(declare -f modules_switch)"
  modules_switch() { echo modules_switch; real_modules_switch; }
  if [[ -n ${BREAK:-} ]]; then eval "$BREAK() { exit 1; }"; fi
  if [[ -n ${OPEN:-} ]]; then modules_before() { echo modules_before; MODULES_AGAIN+=(game-dev/godot); }; fi
  todo() { :; }
  DOT_ASKPASS=${YES-x}
  modules_set "$@" | sed -nE '/^[a-z_]+$/p' | words
)
on look programming
rm -rf "$HOME/.local/state"
eq "turning game dev on" "modules_switch modules_system apps_modules link_home vscodium_install godot_install unity_install unreal_install gnome_dev_install" "$(change look programming game-dev)"
eq "it's on, with what it needs" "look programming game-dev" "$(load fedora; modules_on | tops)"
eq "turning the look off" "modules_before modules_switch link_home modules_after" "$(change game-dev)"
eq "programming off" "modules_before modules_switch link_home modules_after" "$(change)"
eq "rattle" "modules_switch modules_system apps_modules link_home toolchains_install neovim_install claude_install rattle_install" "$(change rattle)"
eq "rattle off" "modules_before modules_switch link_home modules_after claude_install" "$(change claude)"
change >/dev/null
eq "nothing is on" "" "$(load fedora; modules_on | words)"
eq "nothing to change" "" "$(change)"
# a change that's cut short is carried on with, whichever way it went, and a whole one leaves nothing behind
no "it stops" eval '(BREAK=modules_system change gaming) >/dev/null'
eq "it's on already" gaming "$(load fedora; modules_on | tops)"
eq "the window knows" '["gaming"]' "$(load fedora; modules_json | jq -c '[.[] | select(.unfinished and .parent == null).id]')"
eq "the plan does" '["gaming"]' "$(load fedora; modules_plan gaming | jq -c .added)"
eq "trying again does it" "modules_switch modules_system apps_modules link_home gaming_install" "$(change gaming)"
eq "and that's that" "" "$(change gaming)"
no "stopped again" eval '(BREAK=modules_system change gaming social) >/dev/null'
(load fedora; modules_settled; eq "dot install settles what's on" "" "$(modules_unfinished)")
# an app that was open leaves its module to do again
change gaming programming game-dev >/dev/null
OPEN=1 change gaming programming >/dev/null
eq "once it's closed" "modules_before modules_switch link_home modules_after vscodium_install" "$(change gaming programming)"
eq "done" "" "$(change gaming programming)"
# one app of a module: its own steps, and the module's other apps as they were
change look >/dev/null
eq "discord" "modules_switch modules_system apps_modules link_home" "$(change look social/discord)"
eq "godot" "modules_switch modules_system apps_modules link_home toolchains_install neovim_install godot_install claude_install" "$(change look social/discord claude game-dev/godot)"
eq "and unity" "modules_switch modules_system apps_modules link_home unity_install claude_install gnome_dev_install" "$(change look social/discord claude game-dev/godot game-dev/unity)"
eq "vscodium has their extensions" "modules_switch modules_system apps_modules link_home vscodium_install" "$(change look social/discord claude game-dev/godot game-dev/unity programming/languages programming/vscodium)"
eq "godot off" "modules_before modules_switch link_home modules_after vscodium_install claude_install" "$(change look social/discord claude game-dev/unity programming/languages programming/vscodium)"
change look >/dev/null
on look
(
  load fedora
  tty_ok() { return 1; }
  modules_set >/dev/null
  eq "with nobody to say yes, nothing goes" look "$(modules_on | words)"
  no "a module that isn't there" eval '(modules_set nonsense 2>/dev/null)'
)

# what one part set up for another: claude's browser server is on chromium, and on a mac unity opens vscodium
on look programming claude
eq "chromium off" "modules_before modules_switch link_home modules_after claude_install" "$(change look programming/languages programming/vscodium claude)"
eq "chromium on" "modules_switch modules_system apps_modules link_home claude_install" "$(change look programming claude)"
before() (
  load macos
  unity_uninstall() { echo "unity ${1:-itself}"; }
  godot_uninstall() { :; }
  vscodium_uninstall() { echo debugger; }
  MODULES_REMOVED=" $1 "
  # shellcheck disable=SC2086 # the ids are words
  mapfile -t MODULES_WANT < <(modules_with $2)
  modules_before | words
)
eq "vscodium off with unity on" "unity programming/vscodium" "$(before programming/vscodium "programming/languages game-dev/unity")"
eq "both off" "debugger unity itself" "$(before "programming/vscodium game-dev/unity" look)"
eq "languages off, and vscodium has the debugger still" "" "$(before programming/languages programming/vscodium)"
eq "vscodium off, and neovim has it still" "" "$(before programming/vscodium programming/languages)"
(
  load macos
  MODULES_CHANGING=1
  unity_running() { return 0; }
  stub defaults "echo $(load macos; unity_code_link)"
  unity_uninstall programming/vscodium 2>/dev/null
  eq "unity open: vscodium is what's left to do" programming/vscodium "${MODULES_AGAIN[*]}"
)
# a change from before parts that was cut short names modules alone, which means all of each
(
  load fedora
  mkdir -p "${UNFINISHED%/*}"
  echo social >"$UNFINISHED"
  eq "all its parts" "social social/discord social/spotify social/obsidian" "$(modules_unfinished | words)"
  printf 'social\nsocial/spotify\n' >"$UNFINISHED"
  eq "and one from since, its own" "social social/spotify" "$(modules_unfinished | words)"
  echo gaming >"$UNFINISHED"
)
on look gaming
eq "so it's carried on with" "modules_switch modules_system apps_modules link_home gaming_install" "$(change look gaming)"

# it asks only about open apps that the change touches
(
  load fedora
  open_app_pids() { echo 1; }
  on gaming creative
  eq "an update asks about what's on" "Steam Blender" "$(open_apps | words)"
  MODULES_CHANGING=1 MODULES_ADDED=" local-ai " MODULES_REMOVED=" gaming gaming/steam "
  eq "a change about what changes" "Steam LM Studio" "$(open_apps | words)"
)
on look

# install and update leave out the steps of what's off
steps() (
  load "$1"
  for f in $(declare -F | awk '{ print $3 }' | grep -E '_(install|update)$'); do [[ $f == os_* ]] || eval "$f() { echo $f; }"; done
  for f in keep_sudo open_apps_ask open_apps_restart system_before_update link_home ask_questions set_hostname system_first gui_env; do eval "$f() { :; }"; done
  "$2" | words
)
on look
eq "fedora, the look alone" "system_install apps_install shell_install git_install toolchains_install neovim_install gnome_install" "$(steps fedora os_install)"
eq "its update" "system_update apps_update shell_update toolchains_update neovim_update gnome_update" "$(steps fedora os_update)"
on gaming
eq "macos without the look" "system_install apps_install shell_install git_install toolchains_install neovim_install desktop_install security_install" "$(steps macos os_install)"

# gnome's own look back: only the settings that are still as they were set
(
  load fedora
  export DBUS_SESSION_BUS_ADDRESS=x
  stub gsettings '[[ $1 == reset && $3 == folder-children ]] && : >"$T/folders-reset"; case "$1 $3" in "list-schemas ") echo org.gnome.desktop.interface ;; "get color-scheme") echo "'"'prefer-dark'"'" ;; "get accent-color") echo "'"'pink'"'" ;; "get folder-children") if [[ -e $T/folders-reset ]]; then echo "['"'System'"']"; else echo "['"'internet', 'mine', 'media'"']"; fi ;; "get enabled-extensions") echo "['"'dash-to-dock@micxgx.gmail.com', 'caffeine@patapon.info'"']" ;; esac'
  stub gnome-extensions
  gnome_look_uninstall >/dev/null
  called "gsettings reset org.gnome.desktop.interface color-scheme"
  not_called "gsettings reset org.gnome.desktop.interface accent-color"
  not_called "enable-hot-corners"
  called "gsettings set org.gnome.shell enabled-extensions ['caffeine@patapon.info']"
  not_called "gnome-extensions"
  called "gsettings set org.gnome.desktop.app-folders folder-children ['System', 'mine']"
)

# blockbench's icon, in a size gnome looks in, and gone with blockbench
(
  load fedora
  BLOCKBENCH_ICON=$T/blockbench.png
  link=$HOME/.local/share/icons/hicolor/512x512/apps/blockbench.png
  apps_blockbench_icon
  no "no blockbench, no icon" test -e "$link"
  touch "$BLOCKBENCH_ICON"
  apps_blockbench_icon >/dev/null
  eq "linked" "$BLOCKBENCH_ICON" "$(readlink "$link")"
  rm "$BLOCKBENCH_ICON"
  apps_blockbench_icon
  no "gone with it" test -L "$link"
)

# a yes typed at a terminal turns it off, and anything else leaves it on
cat >"$T/off.sh" <<EOF2
set -euo pipefail
export DOT_OS=fedora
source "$REPO/lib.sh"
load_steps fedora
keep_sudo() { :; }
open_apps_ask() { :; }
os_modules() { modules_switch; }
modules_set
EOF2
on social
python3 "$REPO/tests/type.py" 'n\n' bash "$T/off.sh" >/dev/null
eq "no" social "$(load fedora; modules_on | tops)"
python3 "$REPO/tests/type.py" 'y\n' bash "$T/off.sh" >/dev/null
eq "yes" "" "$(load fedora; modules_on | words)"

# the list: keys typed on a terminal of 80 by 24, and what's on once enter is pressed
cat >"$T/pick.sh" <<EOF2
set -euo pipefail
export DOT_OS=fedora
source "$REPO/lib.sh"
load_steps fedora
stty rows 24 cols 80
modules_pick "Pick." "\$@" >"$T/picked"
EOF2
pick() {
  local keys=$1
  shift
  python3 "$REPO/tests/type.py" "$keys" bash "$T/pick.sh" "$@" >"$T/shown"
  words <"$T/picked"
}
# the first page: programming, game dev, gaming, creative, social, extras, apply; k from the top is apply
eq "apply keeps it" "ok social social/discord" "$(pick 'k\n' social/discord)"
eq "q is no answer" "" "$(pick q social)"
eq "nor is escape" "" "$(pick '\033' social)"
eq "space on a module is all of it" "ok social social/discord social/spotify social/obsidian" "$(pick 'jjjj jj\n')"
eq "and again, none of it" "ok" "$(pick 'jjjj  jj\n')"
eq "enter opens it, and one app goes" "ok social social/discord social/obsidian" "$(pick 'jjjj\nj \033[Djj\n' social)"
ok "a dot for each app" grep -qF '● ○ ●' <(sed 's/\x1b\[[0-9;]*m//g' "$T/shown")
ok "it says what would change" grep -qF "Turns off Spotify." "$T/shown"
eq "right opens it too, and enter turns an app over" "ok social social/obsidian" "$(pick 'jjjj\033[C\nj\nhjj\n' social)"
eq "the last app takes the module" "ok look" "$(pick 'jjjjl hjj\n' look social/discord)"
eq "space on one that's partly on turns on the rest" "ok social social/discord social/spotify social/obsidian" "$(pick 'jjjj jj\n' social/spotify)"
eq "extras" "ok programming programming/languages claude rattle" "$(pick 'jjjjjljjj hj\n')"
ok "what came along is said" grep -qF "Rattle needs Languages and Claude Code, so they're on too." "$T/shown"
eq "space on extras opens it, and turns nothing on" "ok" "$(pick 'jjjjj hj\n')"
eq "an app brings what it needs" "ok programming programming/languages game-dev game-dev/godot" "$(pick 'jl hjjjjj\n')"
eq "all, then none" "ok" "$(pick 'aak\n' social)"
eq "unreal brings vscodium" "programming programming/languages programming/vscodium game-dev game-dev/unreal" "$(load fedora; modules_with game-dev/unreal | words)"

# a small terminal: nothing is drawn past its height, where each redraw would leave lines behind, and the row you're on
# is always there
sed -i '/^stty rows/d' "$T/pick.sh"
for size in 24x80 12x80 6x40 12x20 3x5; do
  SIZE=$size pick 'jjjj jj\n' >"$T/small"
  eq "it works at $size" "ok social social/discord social/spotify social/obsidian" "$(cat "$T/small")"
  while read -r up; do
    ((up < ${size%x*})) || fail "at $size it goes up $up lines"
  done < <(grep -oE $'\033\\[[0-9]+A' "$T/shown" | tr -dc '0-9\n')
  # every drawing has the mark, and the last is on apply
  python3 - "$T/shown" <<'PY' || fail "at $size a drawing has no row marked"
import re, sys
for frame in re.split(r"\x1b\[\d+A", open(sys.argv[1]).read()):
    if "\x1b[J" in frame and "❯" not in frame: sys.exit(1)
PY
done
# ctrl+c ends the list too, and doesn't leave it reading what you type next
cat >"$T/int.sh" <<EOF2
set -euo pipefail
export DOT_OS=fedora
source "$REPO/lib.sh"
load_steps fedora
mapfile -t want < <(modules_pick "Pick." look)
echo "went on"
EOF2
cat >"$T/out.sh" <<EOF2
trap : INT
bash "$T/int.sh"
sleep 0.5
if command -p pgrep -f "$T/int.sh" >/dev/null; then echo "still there"; fi
EOF2
python3 "$REPO/tests/type.py" '\x03' bash "$T/out.sh" >"$T/shown" || true
no "the list is gone" grep -q "still there" "$T/shown"
no "and nothing came of it" grep -q "went on" "$T/shown"
ok "the cursor is back" grep -qF $'\033[?25h' "$T/shown"
