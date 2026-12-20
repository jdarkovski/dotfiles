# shared/modules.sh: the modules: picking them, what install put in for them, and taking that out again when
# one is turned off. shared/modules.txt names them, and lib.sh's list leaves out what belongs to ones that are off
# shellcheck shell=bash

INSTALLED=${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/installed
# the modules whose change was cut short or left something waiting, for the next dot modules to carry on with
UNFINISHED=${INSTALLED%/*}/unfinished
# the ones that have something waiting after this change, such as an app that was open
MODULES_AGAIN=()
# what the change that's being made turns on and off, the ids with spaces around them
MODULES_ADDED="" MODULES_REMOVED=""

# module_list: the id of every module there is on this os, one a line
module_list() {
  list "$DOTFILES/shared/modules.txt" | awk -F'|' -v n="$([[ $(os_id) == macos ]] && echo 5 || echo 4)" '$n != "" { print $1 }'
}

# module_field <module> <name|needs|what>: one of its fields in modules.txt
module_field() {
  local n
  case $2 in
    name) n=2 ;;
    needs) n=3 ;;
    what) if [[ $(os_id) == macos ]]; then n=5; else n=4; fi ;;
  esac
  list "$DOTFILES/shared/modules.txt" | awk -F'|' -v id="$1" -v n="$n" '$1 == id { print $n }'
}

# module_names <module>...: their names, as a sentence has them
module_names() {
  local id
  local -a names=()
  for id; do names+=("$(module_field "$id" name)"); done
  ((${#names[@]})) && and_list "${names[@]}"
}

# modules_with <module>...: those and every one they need, in modules.txt's order
modules_with() {
  local id need more=1 set=" $* "
  while ((more)); do
    more=0
    for id in $set; do
      for need in $(module_field "$id" needs); do
        if [[ $set != *" $need "* ]]; then set+="$need " more=1; fi
      done
    done
  done
  for id in $(module_list); do if [[ $set == *" $id "* ]]; then echo "$id"; fi; done
}

# modules_needing <module>...: the modules that can't be on without one of those, and those themselves
modules_needing() {
  local id need more=1 set=" $* "
  while ((more)); do
    more=0
    for id in $(module_list); do
      [[ $set != *" $id "* ]] || continue
      for need in $(module_field "$id" needs); do
        if [[ $set == *" $need "* ]]; then set+="$id " more=1; fi
      done
    done
  done
  for id in $(module_list); do if [[ $set == *" $id "* ]]; then echo "$id"; fi; done
}

# modules_minus <set> <module>...: the set's modules that aren't among the others, one a line
modules_minus() {
  local id out=" ${*:2} "
  for id in $1; do if [[ $out != *" $id "* ]]; then echo "$id"; fi; done
}

# modules_save <module>...: these are the ones that are on here
modules_save() {
  local file
  file=$(modules_file)
  mkdir -p "${file%/*}"
  {
    echo "# the dotfiles' modules that are on here; dot modules changes them"
    if (($#)); then printf '%s\n' "$@"; fi
  } >"$file.new"
  mv -f "$file.new" "$file"
}

# installed_note <kind> <name>...: notes what install has just put in, as only that is ever taken out again
installed_note() {
  local kind=$1 name
  shift
  mkdir -p "${INSTALLED%/*}"
  for name; do
    installed_by_us "$kind" "$name" || printf '%s\t%s\n' "$kind" "$name" >>"$INSTALLED"
  done
}

installed_by_us() { grep -qxF -- "$1"$'\t'"$2" "$INSTALLED" 2>/dev/null; }

# installed_forget <kind> <name>: it's gone
installed_forget() {
  [[ -f $INSTALLED ]] || return 0
  grep -vxF -- "$1"$'\t'"$2" "$INSTALLED" >"$INSTALLED.new" || true
  mv -f "$INSTALLED.new" "$INSTALLED"
}

# modules_first: the choice, before install's or update's first step. a computer set up before there were
# modules keeps everything, and what's there of the lists is noted as installed by them. a new one is asked,
# where there's someone to ask, and otherwise has everything
modules_first() {
  local -a all picked
  [[ ! -f $(modules_file) ]] || return 0
  mapfile -t all < <(modules_on)
  if [[ -L $HOME/.local/bin/dot ]]; then
    modules_note_all
    # the languages have a file of their own now, which mise needs before the update's later steps link it
    link_home >&2
  elif [[ ${1:-} == ask ]] && tty_ok; then
    mapfile -t picked < <(modules_pick "Pick what you want. You can change it later with dot modules." look)
    # an empty line first says it was called off
    [[ ${picked[0]:-} == ok ]] || die "nothing was installed"
    all=("${picked[@]:1}")
  fi
  modules_save "${all[@]}"
}

# modules_note_all: everything in the lists that's here already, noted as installed
modules_note_all() {
  local kind name
  while IFS=$'\t' read -r kind name; do
    if module_item_here "$kind" "$name"; then installed_note "$kind" "$name"; fi
  done < <(module_items list; module_items list_off)
}

# modules_removals: what turning modules off leaves to take out: "kind<tab>name" for each thing whose modules
# are all off, that install put in, and that's still here
modules_removals() {
  local kind name
  while IFS=$'\t' read -r kind name; do
    if [[ -n $name ]] && installed_by_us "$kind" "$name" && module_item_here "$kind" "$name"; then
      printf '%s\t%s\n' "$kind" "$name"
    fi
  done < <(module_items list_off) | module_os_goes
}

# modules_unneeded <needers> <name>...: the ones that nothing that stays needs, one a line. needers <name> prints
# what needs one, and fails when that can't be told, which keeps it. keeping one can keep another, so this
# repeats until nothing changes
modules_unneeded() {
  local needers=$1 name needer why kept=1
  shift
  local -a remove=("$@") left
  local -A needs=()
  while ((kept && ${#remove[@]})); do
    kept=0 left=()
    for name in "${remove[@]}"; do
      why=""
      if [[ -z ${needs[$name]+known} ]] && ! needs[$name]=$("$needers" "$name"); then
        why="what needs it couldn't be told"
      else
        needer=$(grep -vxF -f <(printf '%s\n' "${remove[@]}") <<<"${needs[$name]}" | grep -m 1 . || true)
        if [[ -n $needer ]]; then why="$needer needs it"; fi
      fi
      if [[ -n $why ]]; then
        [[ -n ${MODULES_PLANNING:-} ]] || say "keeping $name, as $why" >&2
        kept=1
      else
        left+=("$name")
      fi
    done
    remove=("${left[@]}")
  done
  if ((${#remove[@]})); then printf '%s\n' "${remove[@]}"; fi
}

# module_items <list|list_off>: "kind<tab>name" for each item of each list; the os's own come from
# module_os_items, in its modules.sh
module_items() {
  local which=$1
  module_os_items "$which"
  "$which" "$DOTFILES/shared/vscodium-extensions.txt" | kind_of extension
  "$which" "$DOTFILES/shared/claude-plugins.txt" | kind_of plugin
  "$which" "$DOTFILES/shared/claude-servers.txt" | kind_of server
  "$which" "$DOTFILES/shared/module-tools.txt" | kind_of tool
}

kind_of() { sed "s/^/$1"$'\t/'; }

# module_item_here <kind> <name>: whether it's installed. what codium and claude have is asked for once, and
# a server is looked up in claude's file, as claude starts each one it's asked about
module_item_here() {
  case $1 in
    extension)
      have codium || return 1
      : "${MODULES_EXTENSIONS:=$(codium --list-extensions 2>/dev/null </dev/null)}"
      grep -qixF -- "$2" <<<"$MODULES_EXTENSIONS"
      ;;
    plugin)
      have claude || return 1
      : "${MODULES_PLUGINS:=$(claude plugin list --json 2>/dev/null </dev/null | jq -r '.[] | select(.scope == "user") | .id')}"
      grep -qxF -- "$2" <<<"$MODULES_PLUGINS"
      ;;
    server) have claude && jq -e --arg name "$2" '.mcpServers | has($name)' "$HOME/.claude.json" >/dev/null 2>&1 ;;
    tool)
      case $2 in
        claude) [[ -L $HOME/.local/bin/claude && $(readlink "$HOME/.local/bin/claude") == "$HOME/.local/share/claude/"* ]] ;;
        ghidra) [[ -L $HOME/.local/opt/ghidra ]] ;;
        rust) [[ -x ${CARGO_HOME:-$HOME/.cargo}/bin/rustup ]] ;;
        godot) [[ $(os_id) != macos && -x $HOME/.local/bin/godot ]] ;;
        unity-cli) [[ -x $HOME/.local/bin/unity ]] ;;
        lm-studio) [[ $(os_id) != macos && -x ${LMSTUDIO:-} ]] ;;
        rattle) [[ -n ${RATTLE:-} && -d $RATTLE ]] ;;
      esac
      ;;
    *) module_os_item_here "$1" "$2" ;;
  esac
}

# module_item_name <kind> <name>: what it's called, for someone who's never seen the lists
module_item_name() {
  case $1 in
    extension) echo "VSCodium extension $2" ;;
    plugin) echo "Claude plugin ${2%@*}" ;;
    server) echo "Claude server $2" ;;
    tool) case $2 in
      claude) echo "Claude Code" ;;
      rust) echo "Rust" ;;
      ghidra) echo "Ghidra" ;;
      godot) echo "Godot" ;;
      unity-cli) echo "Unity CLI" ;;
      lm-studio) echo "LM Studio" ;;
      rattle) echo "Rattle" ;;
    esac ;;
    *) module_os_item_name "$1" "$2" ;;
  esac
}

# modules_remove: takes out what modules_removals lists. what claude and vscodium hold goes first, while
# they're still there; one that doesn't go is said, and stays noted, so the next dot modules tries again
modules_remove() {
  local kind name only
  local -a lines
  mapfile -t lines < <(modules_removals)
  for only in server plugin extension; do
    for name in "${lines[@]}"; do
      kind=${name%%$'\t'*} name=${name#*$'\t'}
      [[ $kind == "$only" ]] || continue
      say "removing $(module_item_name "$kind" "$name")"
      case $kind in
        server) quiet claude mcp remove --scope user "$name" ;;
        plugin) quiet claude plugin uninstall "$name" --scope user ;;
        extension) quiet codium --uninstall-extension "$name" ;;
      esac || { warn "couldn't remove $(module_item_name "$kind" "$name")"; continue; }
      installed_forget "$kind" "$name"
    done
  done
  module_os_remove "${lines[@]}"
  for name in "${lines[@]}"; do
    kind=${name%%$'\t'*} name=${name#*$'\t'}
    [[ $kind == tool ]] || continue
    say "removing $(module_item_name tool "$name")"
    module_tool_remove "$name" || { warn "couldn't remove $(module_item_name tool "$name")"; continue; }
    installed_forget tool "$name"
  done
}

# module_tool_remove <tool>: the programs that came from their own sites. what you made with one stays: its
# settings, your projects, the models lm studio fetched
module_tool_remove() {
  local bin=$HOME/.local/bin opt=$HOME/.local/opt share=${XDG_DATA_HOME:-$HOME/.local/share} link
  case $1 in
    claude)
      rm -f "$bin/claude"
      rm -rf "$HOME/.local/share/claude"
      ;;
    ghidra)
      link=$(readlink "$opt/ghidra")
      rm -f "$opt/ghidra"
      if [[ $link == ghidra-Ghidra_* ]]; then rm -rf "${opt:?}/$link"; fi
      ;;
    rust) "${CARGO_HOME:-$HOME/.cargo}/bin/rustup" toolchain uninstall stable ;;
    godot)
      rm -f "$bin/godot" "$share/applications/org.godotengine.Godot.desktop" \
        "$share/icons/hicolor/scalable/apps/godot.svg" "$share/mime/packages/org.godotengine.Godot.xml" \
        "$share/godot-launcher.tag"
      if have update-mime-database; then update-mime-database "$share/mime" >/dev/null 2>&1 || true; fi
      ;;
    unity-cli) rm -f "$bin/unity" "$bin"/unity.previous* "$HOME/.unity/bin/unity" ;;
    lm-studio)
      rm -rf "${LMSTUDIO%/*}"
      rm -f "$share/applications/ai.elementlabs.lmstudio.desktop"
      ;;
    rattle) rattle_remove ;;
  esac
}

# modules_plan <module>...: what having these on, and no others, would change, as json for the window: the
# modules that would be on, be added and go, and the names of what would be uninstalled
modules_plan() {
  local -a want added removed gone
  mapfile -t want < <(modules_with "$@")
  mapfile -t added < <(modules_turning on "${want[@]}")
  mapfile -t removed < <(modules_turning off "${want[@]}")
  mapfile -t gone < <(modules_gone "${want[@]}")
  jq -nc --arg want "${want[*]}" --arg added "${added[*]}" --arg removed "${removed[*]}" \
    --arg gone "$(printf '%s\n' "${gone[@]}")" '
    def words: split(" ") | map(select(. != ""));
    {on: ($want | words), added: ($added | words), removed: ($removed | words),
      uninstalled: ($gone | split("\n") | map(select(. != "")))}'
}

# modules_turning <on|off> <module>...: the modules that go on, or off, when those are to be on and no others,
# with the ones an unfinished change left halfway
modules_turning() {
  local which=$1 id now left want goes
  shift
  want=" $* " now=" $(modules_on | paste -sd' ' -) " left=" $(modules_unfinished | paste -sd' ' -) "
  for id in $(module_list); do
    if [[ $want == *" $id "* ]]; then goes=on; else goes=off; fi
    [[ $goes == "$which" ]] || continue
    if [[ $left == *" $id "* || ($goes == on && $now != *" $id "*) || ($goes == off && $now == *" $id "*) ]]; then
      echo "$id"
    fi
  done
}

modules_unfinished() { if [[ -f $UNFINISHED ]]; then cat "$UNFINISHED"; fi; }

# modules_leave [module]...: the ones the next dot modules carries on with
modules_leave() {
  if (($#)); then
    mkdir -p "${UNFINISHED%/*}"
    printf '%s\n' "$@" | sort -u >"$UNFINISHED"
  else
    rm -f "$UNFINISHED"
  fi
}

# modules_settled: dot install has just done everything for the modules that are on
modules_settled() {
  local -a left
  mapfile -t left < <(modules_unfinished | grep -vxF -f <(modules_on) || true)
  modules_leave "${left[@]}"
}

# undo_again <module>: how to undo the rest of what a module set up, once the app that's in the way is closed
undo_again() { if [[ -n ${MODULES_CHANGING:-} ]]; then echo "dot modules off $1"; else echo "dot uninstall again"; fi; }

# modules_gone <module>...: the names of what would be uninstalled with only these on. a second choice, in a
# folder of its own, stands in for the one that's saved
modules_gone() {
  local tmp kind name
  tmp=$(mktemp -d)
  (
    # the notes stay where they are, as INSTALLED is set already
    modules_file() { echo "$tmp/modules"; }
    modules_save "$@"
    # shellcheck disable=SC2034 # modules_unneeded reads it
    MODULES_PLANNING=1
    while IFS=$'\t' read -r kind name; do module_item_name "$kind" "$name"; done < <(modules_removals) | sort -fu
  )
  rm -rf "$tmp"
}

# modules_json: every module, for the window
modules_json() {
  local id
  for id in $(module_list); do
    jq -nc --arg id "$id" --arg name "$(module_field "$id" name)" --arg what "$(module_field "$id" what)" \
      --arg needs "$(module_field "$id" needs)" --argjson on "$(module_on "$id" && echo true || echo false)" \
      --argjson unfinished "$(grep -qxF "$id" <<<"$(modules_unfinished)" && echo true || echo false)" \
      '{id: $id, name: $name, what: $what, needs: ($needs | split(" ") | map(select(. != ""))), on: $on, unfinished: $unfinished}'
  done | jq -sc .
}

# modules_set <module>...: turns these on and every other off, once you've said yes to what goes; the window has
# asked already
modules_set() {
  local id reply=""
  local -a want added removed gone
  for id; do
    if ! grep -qxF -- "$id" <<<"$(module_list)"; then
      die "there's no $id module; they are $(module_list | paste -sd' ' -)"
    fi
  done
  mapfile -t want < <(modules_with "$@")
  mapfile -t added < <(modules_turning on "${want[@]}")
  mapfile -t removed < <(modules_turning off "${want[@]}")
  mapfile -t gone < <(modules_gone "${want[@]}")
  if ((${#added[@]} + ${#removed[@]} + ${#gone[@]} == 0)); then
    say "nothing to change"
    return 0
  fi
  if ((${#added[@]})); then say "turning on $(module_names "${added[@]}")"; fi
  if ((${#removed[@]})); then say "turning off $(module_names "${removed[@]}")"; fi
  if ((${#removed[@]} + ${#gone[@]})) && [[ -z ${DOT_ASKPASS:-} ]]; then
    if ((${#gone[@]})); then
      printf '\nThese will be uninstalled. Your files, saves and projects stay.\n\n'
      printf '  - %s\n' "${gone[@]}"
      echo
    fi
    ask reply "Go ahead? y or n" n
    if [[ $reply != [yY]* ]]; then
      say "nothing was changed"
      return 0
    fi
  fi
  MODULES_ADDED=" ${added[*]} " MODULES_REMOVED=" ${removed[*]} "
  # shellcheck disable=SC2034 # open_app_wanted reads it
  MODULES_CHANGING=1
  MODULES_WANT=("${want[@]}")
  keep_sudo
  open_apps_ask
  os_modules
  modules_leave "${MODULES_AGAIN[@]}"
}

# module_changed <module>...: true when one of them has just been turned on or off
module_changed() {
  local id
  for id; do
    if [[ "$MODULES_ADDED$MODULES_REMOVED" == *" $id "* ]]; then return 0; fi
  done
  return 1
}

# modules_switch: the new choice saved, between the last step that needs the old one and the first that needs
# the new one. until the rest is done it counts as unfinished, so a change that fails from here on can be tried again
modules_switch() {
  # shellcheck disable=SC2086 # the ids are words
  modules_leave $MODULES_ADDED $MODULES_REMOVED
  modules_save "${MODULES_WANT[@]}"
}

# modules_steps <function|name|module...>...: the steps that a changed module has, as run_steps takes them: one
# whose module, or any of them, has changed and is on
modules_steps() {
  local step fn name modules id
  for step; do
    IFS='|' read -r fn name modules <<<"$step"
    for id in $modules; do
      if module_changed "$id" && [[ " ${MODULES_WANT[*]} " == *" ${modules%% *} "* ]]; then
        echo "$fn|$name"
        break
      fi
    done
  done
}

# modules_pick <title> <module>...: a list to turn modules on and off in, beginning with those on. it prints ok
# and then the ones picked, one a line, or nothing when it's called off; the list itself is drawn on the terminal
modules_pick() {
  local title=$1 key rest id i at=0 note="" drawn=0 on
  local -a ids picked others
  shift
  mapfile -t ids < <(module_list)
  on=" $(modules_with "$@" | paste -sd' ' -) "
  local -A label has
  for id in "${ids[@]}"; do label[$id]=$(module_field "$id" name) has[$id]=$(module_field "$id" what); done
  {
    # the cursor is back however this ends
    trap 'printf "\033[?25h" >/dev/tty' EXIT
    printf '\033[?25l\n\033[1m%s\033[0m\n\n' "$title"
    while :; do
      ((drawn)) && printf '\033[%dA' "$drawn"
      drawn=$((${#ids[@]} + 4))
      modules_pick_row 0 1 Essentials "Terminal, Neovim, Firefox and git. Always on"
      for i in "${!ids[@]}"; do
        id=${ids[i]}
        modules_pick_row "$((i == at))" "$([[ $on == *" $id "* ]] && echo 1 || echo 0)" "${label[$id]}" "${has[$id]}"
      done
      printf '\033[K\n\033[K%s\n' "$note"
      printf '\033[K\033[2mup and down: move   space: on or off   a: all   enter: go ahead   q: cancel\033[0m\n'
      IFS= read -rsn1 key || key=q
      if [[ $key == $'\033' ]]; then
        rest=""
        read -rsn2 -t 0.1 rest || true
        case $rest in '[A' | OA) key=k ;; '[B' | OB) key=j ;; "") key=q ;; *) key=- ;; esac
      fi
      note="" id=${ids[at]}
      case $key in
        k) at=$(((at + ${#ids[@]} - 1) % ${#ids[@]})) ;;
        j) at=$(((at + 1) % ${#ids[@]})) ;;
        ' ')
          if [[ $on == *" $id "* ]]; then
            mapfile -t others < <(modules_needing "$id")
            mapfile -t picked < <(modules_minus "$on" "${others[@]}")
            # the ones that went with it
            mapfile -t others < <(modules_minus "$on" "${picked[@]}" "$id")
            if ((${#others[@]})); then note="$(module_names "${others[@]}") $( ((${#others[@]} == 1)) && echo needs || echo need) ${label[$id]}, so $( ((${#others[@]} == 1)) && echo "that's" || echo "they're") off too."; fi
          else
            # shellcheck disable=SC2086 # the ids are words
            mapfile -t picked < <(modules_with $on "$id")
            # shellcheck disable=SC2086
            mapfile -t others < <(modules_minus "${picked[*]}" $on "$id")
            if ((${#others[@]})); then note="${label[$id]} needs $(module_names "${others[@]}"), so that's on too."; fi
          fi
          on=" ${picked[*]} "
          ;;
        a) if [[ $(wc -w <<<"$on") == "${#ids[@]}" ]]; then on=" "; else on=" ${ids[*]} "; fi ;;
        '') break ;;
        q) on=cancel && break ;;
      esac
    done
    echo
  } </dev/tty >/dev/tty
  [[ $on != cancel ]] || return 0
  echo ok
  # shellcheck disable=SC2086
  modules_with $on
}

# modules_pick_row <here> <on> <name> <what>: one line of the list, cut to the terminal's width
modules_pick_row() {
  local width mark=' ' text=$4
  width=$(stty size 2>/dev/null </dev/tty | cut -d' ' -f2) || width=80
  [[ $width =~ ^[1-9][0-9]*$ ]] || width=80
  ((width > 24)) && text=${text:0:width - 24}
  if (($2)); then mark=x; fi
  if (($1)); then
    printf '\033[K\033[1;34m> [%s] %-14s\033[0m %s\n' "$mark" "$3" "$text"
  else
    printf '\033[K  [%s] %-14s \033[2m%s\033[0m\n' "$mark" "$3" "$text"
  fi
}
