# shared/open-apps.sh: the apps whose steps wait while they're open: an offer to close them first, and at
# the end the ones still running the version from before
# shellcheck shell=bash

# the apps some step leaves alone while they're open
OPEN_APPS=(Steam Blender Godot Unity "LM Studio")
PROC=${PROC:-/proc}

# open_app_pids <app>: its processes, if it's open. steam isn't counted while a game runs, as the game
# would go with it, nor on macos, where no step touches it
open_app_pids() {
  local name
  local -a names=()
  case $1 in
    Steam)
      if [[ $(os_id) == macos ]] || pgrep -f 'SteamLaunch AppId=' >/dev/null; then return 0; fi
      names=(steam)
      ;;
    Blender) names=(blender Blender) ;;
    Godot) names=(godot Godot) ;;
    Unity) pgrep -f "$UNITY_PROCESS" || true ;;
    "LM Studio") names=(lm-studio "LM Studio") ;;
  esac
  for name in "${names[@]}"; do pgrep -x "$name" || true; done
}

# open_app_wanted <app>: whether a step has anything to do with it: one of its modules is on, and is turned on
# or off now where that's what is happening
open_app_wanted() {
  local id ids
  case $1 in
    Steam) ids=gaming/steam ;;
    Blender) ids="claude game-dev/blender creative/blender" ;;
    Godot) ids=game-dev/godot ;;
    Unity) ids=game-dev/unity ;;
    "LM Studio") ids=local-ai ;;
  esac
  for id in $ids; do
    if [[ -n ${MODULES_CHANGING:-} ]]; then
      if module_changed "$id"; then return 0; fi
    elif module_on "$id"; then
      return 0
    fi
  done
  return 1
}

# open_apps: the ones that are open, one a line
open_apps() {
  local app
  for app in "${OPEN_APPS[@]}"; do
    open_app_wanted "$app" || continue
    if [[ -n $(open_app_pids "$app") ]]; then echo "$app"; fi
  done
}

# and_list <word>...: "a", "a and b", "a, b and c"
and_list() {
  local out=$1
  shift
  while (($# > 1)); do
    out+=", $1"
    shift
  done
  printf '%s\n' "$out${1:+ and $1}"
}

# open_apps_answer <again> <app>...: close or leave, from the update window when that runs this, or else from
# the terminal; with nobody to ask, leave
open_apps_answer() {
  local again=$1 reply="" them=them are=are
  shift
  if [[ -n ${DOT_ASKPASS:-} ]]; then
    # a window from before it could ask this gives no socket for it, and its terminal is out of sight
    [[ -n ${DOT_APPS_SOCKET:-} ]] || return 0
    progress apps "$(IFS='|' && echo "$*")"
    DOT_ASKPASS_SOCKET=$DOT_APPS_SOCKET "$DOT_ASKPASS" || true
    return 0
  fi
  tty_ok || return 0
  if (($# == 1)); then them=it are=is; fi
  if ((again)); then
    ask reply "$(and_list "$@") $are still open; save your work if you're asked to. Try closing $them again? y or n" n
  else
    ask reply "$(and_list "$@") $are open, and some steps skip $them until $them closed. Close $them now? You can save your work first. y or n" n
  fi
  if [[ $reply == [yY]* ]]; then echo close; fi
}

# open_app_close <app>: asks it to close the way its close button does, so it can offer to save. gnome lets
# nothing but itself do that, so there the icon in the top bar does (CloseWindows, in extension.js); steam and
# lm studio, which stay on without a window, have nothing to save and a way of their own
open_app_close() {
  local pids
  if [[ $(os_id) == macos ]]; then
    osascript -e 'ignoring application responses' -e "tell application \"$1\" to quit" -e 'end ignoring' >/dev/null 2>&1 || true
    return 0
  fi
  case $1 in
    Steam) steam -shutdown >/dev/null 2>&1 </dev/null || true ;;
    "LM Studio") pkill -TERM -o -x lm-studio || true ;;
    *)
      pids=$(open_app_pids "$1" | paste -sd, -)
      [[ -n $pids ]] || return 0
      gdbus call --session --dest org.gnome.Shell --object-path /dotfiles/Updates \
        --method dotfiles.Updates.CloseWindows "[$pids]" >/dev/null 2>&1 || true
      ;;
  esac
}

# open_apps_ask: offers to close the apps that are open, and asks again about any that stay, until they're
# closed or you'd rather carry on
open_apps_ask() {
  local app again=0 i
  local -a open
  while mapfile -t open < <(open_apps) && ((${#open[@]})); do
    [[ $(open_apps_answer "$again" "${open[@]}") == close ]] || return 0
    say "closing $(and_list "${open[@]}")"
    progress closing "$(and_list "${open[@]}")"
    for app in "${open[@]}"; do open_app_close "$app"; done
    for ((i = 0; i < ${OPEN_APPS_WAIT:-40}; i++)); do
      [[ -n $(open_apps) ]] || break
      sleep 0.5
    done
    progress closing
    again=1
  done
}

# open_apps_restart: the apps that are open on a program file that has been replaced, so on the version from
# before; linux says so of each process, and macos doesn't
open_apps_restart() {
  local exe app
  local -a old=()
  [[ -d $PROC ]] || return 0
  while IFS= read -r exe; do
    case ${exe% (deleted)} in
      */firefox/firefox) app=Firefox ;;
      */chromium-browser/chromium-browser) app=Chromium ;;
      */bin/ghostty) app=Ghostty ;;
      */codium/codium) app=VSCodium ;;
      */vesktop) app=Vesktop ;;
      */bin/blender) app=Blender ;;
      */bin/godot) app=Godot ;;
      */bin/obs) app="OBS Studio" ;;
      */unityhub) app="Unity Hub" ;;
      */blockbench) app=Blockbench ;;
      */bin/ghb) app=HandBrake ;;
      */bin/easyeffects) app=EasyEffects ;;
      *) continue ;;
    esac
    [[ " ${old[*]/#/|} " == *"|$app "* ]] || old+=("$app")
  done < <(find "$PROC" -mindepth 2 -maxdepth 2 -name exe -lname '* (deleted)' -printf '%l\n' 2>/dev/null | sort -u)
  ((${#old[@]})) || return 0
  todo "close $(and_list "${old[@]}") and open $( ((${#old[@]} == 1)) && echo it || echo them) again, for the new version"
}
