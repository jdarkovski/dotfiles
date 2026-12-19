# tests/test_open_apps.sh: the offer to close the apps that steps wait for, and the note about old versions
# shellcheck shell=bash
# shellcheck disable=SC2016 # a stub's body is expanded when the stub runs
# shellcheck disable=SC2034 # the steps under test read the variables set here
# shellcheck disable=SC2329 # tty_ok and ask are replaced, so no test asks anyone anything
# shellcheck source=helpers.sh
source "$(dirname "$0")/helpers.sh"
load fedora
unset DOT_ASKPASS DOT_APPS_SOCKET
OPEN_APPS_WAIT=1
PROC=$T/proc
sleep() { :; }
# each line of $T/open is a process that's running, by name; closing one takes its line out
stub pgrep 'grep -nxF -- "${!#}" "$T/open" | cut -d: -f1 | grep .'
stub steam 'sed -i /^steam$/d "$T/open"'
stub pkill 'sed -i "/^${!#}$/d" "$T/open"'
stub gdbus '[[ -e $T/unsaved ]] || sed -i /^blender$/d "$T/open"'
tty_ok() { true; }
ask() {
  echo "$2" >>"$T/asked"
  printf -v "$1" '%s' "$(head -n 1 "$T/answers")"
  sed -i 1d "$T/answers"
}
# open <process>... -- <answer>...: what's running, and what you say
open() {
  : >"$T/asked"
  : >"$T/calls"
  : >"$T/open"
  : >"$T/answers"
  while [[ $1 != -- ]]; do
    echo "$1" >>"$T/open"
    shift
  done
  shift
  if (($#)); then printf '%s\n' "$@" >"$T/answers"; fi
}

eq "one" a "$(and_list a)"
eq "two" "a and b" "$(and_list a b)"
eq "three" "a, b and c" "$(and_list a b c)"

open firefox --
open_apps_ask
eq "nothing in the way: no question" "" "$(cat "$T/asked")"

open steam blender -- n
open_apps_ask
ok "names them" grep -q "^Steam and Blender are open" "$T/asked"
eq "left open" "steam blender" "$(paste -sd' ' "$T/open")"

open steam blender lm-studio -- y
open_apps_ask >/dev/null
eq "closed" "" "$(cat "$T/open")"
eq "asked once" 1 "$(wc -l <"$T/asked")"
called "steam -shutdown"
# steam has gone from the list by then, so blender is first in it
called "dotfiles.Updates.CloseWindows [1]"
not_called "pkill -TERM -o -x blender"

# one that's asking to save: asked again, then left
touch "$T/unsaved"
open blender -- y n
open_apps_ask >/dev/null
ok "asks again" grep -q "^Blender is still open" "$T/asked"
eq "left alone" blender "$(cat "$T/open")"
not_called "pkill"
rm "$T/unsaved"

open steam "SteamLaunch AppId=" -- y
open_apps_ask
eq "steam isn't offered with a game running" "" "$(cat "$T/asked")"

# nobody to ask
open blender --
(tty_ok() { false; }; open_apps_ask)
eq "no terminal: left open" blender "$(cat "$T/open")"

# the update window: asked over its own socket, and one that's too old to ask is never waited for
printf '#!/bin/bash\necho "$DOT_ASKPASS_SOCKET" >>"$T/calls"\necho close\n' >"$T/askpass"
chmod +x "$T/askpass"
export DOT_ASKPASS=$T/askpass
PROGRESS=$T/progress
open blender --
open_apps_ask
eq "an older window" blender "$(cat "$T/open")"
export DOT_APPS_SOCKET=$T/apps DOT_ASKPASS_SOCKET=$T/password
open steam blender --
open_apps_ask >/dev/null
called "$T/apps"
not_called "$T/password"
eq "closed from the window" "" "$(cat "$T/open")"
ok "says which" grep -qx "apps	Steam|Blender" "$PROGRESS"
eq "nothing in the terminal" "" "$(cat "$T/asked")"
unset DOT_ASKPASS DOT_APPS_SOCKET DOT_ASKPASS_SOCKET
PROGRESS=""

# the ones on an old version
open_apps_restart
eq "none" 0 "${#TODOS[@]}"
mkdir -p "$PROC"/{1,2,3,4}
ln -s "/usr/lib64/firefox/firefox (deleted)" "$PROC/1/exe"
ln -s "/usr/lib64/firefox/firefox (deleted)" "$PROC/2/exe"
ln -s "/usr/bin/blender" "$PROC/3/exe"
open_apps_restart
eq "one" "close Firefox and open it again, for the new version" "${TODOS[*]}"
TODOS=()
ln -s "/usr/bin/ghostty (deleted)" "$PROC/4/exe"
open_apps_restart
eq "two" "close Ghostty and Firefox and open them again, for the new version" "${TODOS[*]}"
