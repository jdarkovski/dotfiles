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
all="look programming game-dev gaming creative claude local-ai social"

# lists: an item is there while any of its modules is on
cat >"$T/items" <<'LIST'
always
name@market   # no tag: the @ is part of the name
game @gaming
blender @game-dev @creative  # shared
two words @social
light @!programming
LIST
(
  load fedora
  eq "all of them, with no choice made" "$all" "$(modules_on | words)"
  eq "every item then" "always name@market game blender two words" "$(list "$T/items" | words)"
  on creative
  eq "the ones that are on" "always name@market blender light" "$(list "$T/items" | words)"
  eq "and the others" "game two words" "$(list_off "$T/items" | words)"
  eq "one module's" "blender" "$(list_of game-dev "$T/items" | words)"
  on
  eq "essentials alone" "always name@market light" "$(list "$T/items" | words)"
  ok "a module that's on" module_on "$(on gaming; echo gaming)"
  no "and one that isn't" module_on social
)
(load ubuntu && on gaming && eq "a server has no modules" "always name@market game blender two words" "$(list "$T/items" | words)")

# every tag in every list names a module, and every module has what the window and the terminal show
tags=$(sed 's/#.*//' "$REPO"/{shared,fedora,macos}/*.txt | grep -oE '[[:space:]]@!?[a-z][a-z-]*([[:space:]]|$)' | tr -d ' @!' | sort -u)
(
  load fedora
  for tag in $tags; do ok "$tag is a module" grep -qxF "$tag" <<<"$(module_list)"; done
  for id in $(module_list); do
    ok "$id says what it is" test -n "$(module_field "$id" what)"
    for need in $(module_field "$id" needs); do ok "$id needs a module" grep -qxF "$need" <<<"$(module_list)"; done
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
  eq "rattle brings claude, and that programming" "programming claude rattle" "$(modules_with rattle | words)"
  eq "game dev brings programming" "programming game-dev" "$(modules_with game-dev | words)"
  eq "programming takes the ones that need it" "programming game-dev claude rattle" "$(modules_needing programming | words)"
  eq "gaming takes none" gaming "$(modules_needing gaming | words)"
  ok "rattle can be picked on fedora" grep -qx rattle <<<"$(module_list)"
  no "and isn't there on a mac" grep -qx rattle <<<"$(DOT_OS=macos module_list)"
  eq "the mac has the rest" "$all" "$(DOT_OS=macos module_list | words)"
  eq "minus" "a c" "$(modules_minus "a b c" b d | words)"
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
  eq "everything" "$all" "$(modules_on | words)"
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
  eq "nothing changes" "$all" "$(modules_on | words)"
  for item in "rpm steam" "rpm zsh" "flatpak com.spotify.Client" "extension kleber-swf.unity-code-snippets" "plugin godot@dotfiles" "server brp" "gnome blur-my-shell@aunetx"; do
    ok "$item is noted" installed_by_us "${item% *}" "${item#* }"
  done
  no "what isn't there isn't" installed_by_us rpm lutris
  eq "with everything on, nothing goes" "" "$(modules_removals)"
  eq "what would go without gaming" '{"on":["look","programming"],"added":[],"removed":["game-dev","gaming","creative","claude","local-ai","social"],"uninstalled":["Claude plugin godot","Claude server brp","com.spotify.Client","gamescope","steam","VSCodium extension kleber-swf.unity-code-snippets"]}' \
    "$(modules_plan look programming)"
  eq "and nothing has changed yet" "$all" "$(modules_on | words)"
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
  MODULES_WANT=(look programming game-dev creative claude local-ai)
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
    neovim_install vscodium_install godot_install unity_install claude_install gnome_look_install \
    gnome_dev_install gaming_install llm_install rattle_install; do
    eval "$f() { echo $f; }"
  done
  eval "real_$(declare -f modules_switch)"
  modules_switch() { echo modules_switch; real_modules_switch; }
  if [[ -n ${BREAK:-} ]]; then eval "$BREAK() { exit 1; }"; fi
  if [[ -n ${OPEN:-} ]]; then modules_before() { echo modules_before; MODULES_AGAIN+=(game-dev); }; fi
  todo() { :; }
  DOT_ASKPASS=${YES-x}
  modules_set "$@" | sed -nE '/^[a-z_]+$/p' | words
)
on look programming
rm -rf "$HOME/.local/state"
eq "turning game dev on" "modules_switch modules_system apps_modules link_home vscodium_install godot_install unity_install gnome_dev_install" "$(change look game-dev)"
eq "it's on, with what it needs" "look programming game-dev" "$(load fedora; modules_on | words)"
eq "turning the look off" "modules_before modules_switch link_home modules_after" "$(change game-dev)"
eq "programming off" "modules_before modules_switch link_home modules_after" "$(change)"
eq "rattle" "modules_switch modules_system apps_modules link_home toolchains_install neovim_install vscodium_install claude_install rattle_install" "$(change rattle)"
eq "rattle off" "modules_before modules_switch link_home modules_after claude_install" "$(change programming claude)"
change >/dev/null
eq "nothing is on" "" "$(load fedora; modules_on | words)"
eq "nothing to change" "" "$(change)"
# a change that's cut short is carried on with, whichever way it went, and a whole one leaves nothing behind
no "it stops" eval '(BREAK=modules_system change gaming) >/dev/null'
eq "it's on already" gaming "$(load fedora; modules_on | words)"
eq "the window knows" '["gaming"]' "$(load fedora; modules_json | jq -c '[.[] | select(.unfinished).id]')"
eq "the plan does" '["gaming"]' "$(load fedora; modules_plan gaming | jq -c .added)"
eq "trying again does it" "modules_switch modules_system apps_modules link_home gaming_install" "$(change gaming)"
eq "and that's that" "" "$(change gaming)"
no "stopped again" eval '(BREAK=modules_system change gaming social) >/dev/null'
(load fedora; modules_settled; eq "dot install settles what's on" "" "$(modules_unfinished)")
# an app that was open leaves its module to do again
change gaming game-dev >/dev/null
OPEN=1 change gaming programming >/dev/null
eq "once it's closed" "modules_before modules_switch link_home modules_after vscodium_install" "$(change gaming programming)"
eq "done" "" "$(change gaming programming)"
on look
(
  load fedora
  tty_ok() { return 1; }
  modules_set >/dev/null
  eq "with nobody to say yes, nothing goes" look "$(modules_on | words)"
  no "a module that isn't there" eval '(modules_set nonsense 2>/dev/null)'
)

# it asks only about open apps that the change touches
(
  load fedora
  open_app_pids() { echo 1; }
  on gaming creative
  eq "an update asks about what's on" "Steam Blender" "$(open_apps | words)"
  MODULES_CHANGING=1 MODULES_ADDED=" local-ai " MODULES_REMOVED=" gaming "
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
eq "no" social "$(load fedora; modules_on | words)"
python3 "$REPO/tests/type.py" 'y\n' bash "$T/off.sh" >/dev/null
eq "yes" "" "$(load fedora; modules_on | words)"
