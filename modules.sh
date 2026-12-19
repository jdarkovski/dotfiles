#!/usr/bin/env bash
# modules.sh: turns modules on and off: installs what one brings, or uninstalls it
set -euo pipefail
source "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/lib.sh"
need_bash "$@"

os=$(os_id)
[[ -f $DOTFILES/$os/steps.sh ]] || die "these dotfiles support Fedora, macOS and Ubuntu Server"
load_steps "$os"
declare -F os_modules >/dev/null || die "modules are for Fedora and macOS; a server has the essentials alone"
[[ -L $HOME/.local/bin/dot ]] || die "run dot install first, which asks which modules you want"

cmd=${1:-pick}
(($#)) && shift
case $cmd in
  json) modules_json; exit ;;
  plan) modules_first; modules_plan "$@"; exit ;;
  list)
    for id in $(module_list); do
      printf '%-4s %-12s %s\n' "$(module_on "$id" && echo on || echo off)" "$id" "$(module_field "$id" what)"
    done
    exit
    ;;
  pick | set | on | off) ;;
  *) die "usage: dot modules [list | on <module>... | off <module>...]" ;;
esac

if update_runs; then die "an install, an update or a change of modules is running; try again once it's done"; fi
modules_first
mapfile -t now < <(modules_on)
case $cmd in
  pick)
    tty_ok || die "there's no terminal to ask on: use dot modules on <module>, or off"
    mapfile -t want < <(modules_pick "Turn modules on or off." "${now[@]}")
    [[ ${want[0]:-} == ok ]] || { say "nothing was changed"; exit; }
    want=("${want[@]:1}")
    ;;
  set) want=("$@") ;;
  on) want=("${now[@]}" "$@") ;;
  off)
    for id; do module_list | grep -qxF -- "$id" || die "there's no $id module; they are $(module_list | paste -sd' ' -)"; done
    mapfile -t gone < <(modules_needing "$@")
    mapfile -t want < <(modules_minus "${now[*]}" "${gone[@]}")
    ;;
esac
update_mark
progress step "Checking what changes"
modules_set "${want[@]}"
progress finished
say "done"
todo_print
