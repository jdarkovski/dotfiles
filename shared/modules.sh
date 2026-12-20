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

# modules_table: modules.txt as this os has it, in MODULE_IDS, in order, and MODULE_NAME, MODULE_NEEDS and
# MODULE_WHAT by id. a part's id is its module's and its own, as in social/discord
modules_table() {
  local id name needs what macos _ os
  os=$(os_id)
  MODULE_IDS=()
  declare -gA MODULE_NAME=() MODULE_NEEDS=() MODULE_WHAT=()
  while IFS='|' read -r id name needs what macos _; do
    if [[ $os == macos ]]; then what=$macos; fi
    if [[ -z $id || $id == '#'* || -z $what ]]; then continue; fi
    MODULE_IDS+=("$id")
    MODULE_NAME[$id]=$name MODULE_NEEDS[$id]=$needs MODULE_WHAT[$id]=$what
  done <"$DOTFILES/shared/modules.txt"
}

# module_list: the id of every module and part there is on this os, one a line, each module before its parts
module_list() {
  modules_table
  printf '%s\n' "${MODULE_IDS[@]}"
}

# module_parts <module>: the ids of its parts, if it has any
module_parts() { module_list | awk -v module="$1/" 'index($0, module) == 1'; }

# module_whole <module|part>...: those, and all the parts of each module
module_whole() {
  local id
  for id; do
    echo "$id"
    module_parts "$id"
  done
}

# module_field <module|part> <name|needs|what>: one of its fields in modules.txt
module_field() {
  modules_table
  case $2 in
    name) echo "${MODULE_NAME[$1]:-}" ;;
    needs) echo "${MODULE_NEEDS[$1]:-}" ;;
    what) echo "${MODULE_WHAT[$1]:-}" ;;
  esac
}

# module_names <module|part>...: their names, as a sentence has them
module_names() {
  local id
  local -a names=()
  modules_table
  for id; do names+=("${MODULE_NAME[$id]:-$id}"); done
  if ((${#names[@]})); then and_list "${names[@]}"; fi
}

# modules_with <module|part>...: those and every one they need, in modules.txt's order. a part needs its module, and
# a module with none of its parts there means all of them
modules_with() {
  local id need more=1 set=" $* "
  modules_table
  for id; do
    if [[ $id != */* && $set != *" $id/"* ]]; then set+="$(module_parts "$id" | paste -sd' ' -) "; fi
  done
  while ((more)); do
    more=0
    for id in $set; do
      need=${MODULE_NEEDS[$id]:-}
      if [[ $id == */* ]]; then need+=" ${id%/*}"; fi
      for need in $need; do
        if [[ $set != *" $need "* ]]; then set+="$need " more=1; fi
      done
    done
  done
  for id in "${MODULE_IDS[@]}"; do if [[ $set == *" $id "* ]]; then echo "$id"; fi; done
}

# modules_without <set> <module|part>...: what's left of the set with those off: a module goes with its last part,
# a part with its module, and anything with what it needs
modules_without() {
  local id need part goes left more=1 set=" $1 " out
  shift
  modules_table
  out=" $* "
  while ((more)); do
    more=0
    for id in $set; do
      [[ $out != *" $id "* ]] || continue
      goes=0 left=0
      need=${MODULE_NEEDS[$id]:-}
      if [[ $id == */* ]]; then need+=" ${id%/*}"; fi
      for need in $need; do if [[ $out == *" $need "* ]]; then goes=1; fi; done
      if [[ $set == *" $id/"* ]]; then
        for part in $set; do if [[ $part == "$id"/* && $out != *" $part "* ]]; then left=1; fi; done
        if ((!left)); then goes=1; fi
      fi
      if ((goes)); then out+="$id " more=1; fi
    done
  done
  for id in "${MODULE_IDS[@]}"; do
    if [[ $set == *" $id "* && $out != *" $id "* ]]; then echo "$id"; fi
  done
}

# modules_all_of <module> <set>: whether every part of the module is in the set, as it is for one without parts
modules_all_of() {
  local part
  for part in $(module_parts "$1"); do [[ " $2 " == *" $part "* ]] || return 1; done
}

# modules_said <on|off> <module|part>...: the ones to name for that change: a module stands for its parts where all
# of them come, or where it goes, and otherwise its parts are named
modules_said() {
  local which=$1 id module set
  shift
  set=" $* "
  for id; do
    module=${id%/*}
    if [[ $set == *" $module "* ]] && { [[ $which == off ]] || modules_all_of "$module" "$set"; }; then
      if [[ $id == "$module" ]]; then echo "$id"; fi
    elif [[ $id == */* ]]; then
      echo "$id"
    fi
  done
}

# modules_minus <set> <module>...: the set's modules that aren't among the others, one a line
modules_minus() {
  local id out=" ${*:2} "
  for id in $1; do if [[ $out != *" $id "* ]]; then echo "$id"; fi; done
}

# modules_save <module|part>...: these are the ones that are on here. a module that's all on is saved by itself, so
# it has any part it's given later too
modules_save() {
  local file id set=" $* "
  file=$(modules_file)
  mkdir -p "${file%/*}"
  {
    echo "# the dotfiles' modules that are on here; dot modules changes them"
    for id in $(module_list); do
      [[ $set == *" $id "* ]] || continue
      if [[ $id == */* ]]; then
        modules_all_of "${id%/*}" "$set" || echo "$id"
      elif [[ $set != *" $id/"* ]] || modules_all_of "$id" "$set"; then
        echo "$id"
      fi
    done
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
  mapfile -t added < <(modules_said on "${added[@]}")
  mapfile -t removed < <(modules_said off "${removed[@]}")
  mapfile -t gone < <(modules_gone "${want[@]}")
  jq -nc --arg want "${want[*]}" --arg added "${added[*]}" --arg removed "${removed[*]}" \
    --arg gone "$(printf '%s\n' "${gone[@]}")" '
    def words: split(" ") | map(select(. != ""));
    {on: ($want | words), added: ($added | words), removed: ($removed | words),
      uninstalled: ($gone | split("\n") | map(select(. != "")))}'
}

# modules_say <on|off> <module|part>...: modules_said's, by name
modules_say() {
  local -a said
  mapfile -t said < <(modules_said "$@")
  module_names "${said[@]}"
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

# modules_unfinished: the modules and parts of a change that was cut short. a module named without any of its parts,
# as they were before there were parts, is all of it
modules_unfinished() {
  local id
  local -a left
  [[ -f $UNFINISHED ]] || return 0
  mapfile -t left <"$UNFINISHED"
  for id in "${left[@]}"; do
    if [[ " ${left[*]}" == *" $id/"* ]]; then echo "$id"; else module_whole "$id"; fi
  done
}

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

# modules_json: every module, and after each its parts, for the window
modules_json() {
  local id on left
  on=" $(modules_on | paste -sd' ' -) " left=" $(modules_unfinished | paste -sd' ' -) "
  modules_table
  for id in "${MODULE_IDS[@]}"; do
    printf '%s\t' "$id" "${MODULE_NAME[$id]}" "${MODULE_WHAT[$id]}" "${MODULE_NEEDS[$id]}" \
      "$([[ $on == *" $id "* ]] && echo on)" "$([[ $left == *" $id "* ]] && echo left)"
    echo
  done | jq -Rnc '[inputs | split("\t") | {id: .[0], name: .[1], what: .[2],
    needs: (.[3] | split(" ") | map(select(. != ""))), on: (.[4] == "on"), unfinished: (.[5] == "left"),
    parent: (if .[0] | contains("/") then .[0] | split("/")[0] else null end)}]'
}

# modules_set <module>...: turns these on and every other off, once you've said yes to what goes; the window has
# asked already
modules_set() {
  local id reply=""
  local -a want added removed gone
  for id; do
    if ! grep -qxF -- "$id" <<<"$(module_list)"; then
      die "there's no $id module; dot modules list shows them all"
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
  if ((${#added[@]})); then say "turning on $(modules_say on "${added[@]}")"; fi
  if ((${#removed[@]})); then say "turning off $(modules_say off "${removed[@]}")"; fi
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

# module_changed <module|part>...: true when one of them, or a part of it, has just been turned on or off
module_changed() {
  local id
  for id; do
    if [[ "$MODULES_ADDED$MODULES_REMOVED" == *" $id"[\ /]* ]]; then return 0; fi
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

# modules_pick <title> <module|part>...: a list to turn modules on and off in, beginning with those on. its first page
# has the modules with a dot for each app, extras, for the ones that are a single thing, and apply; each opens a page
# with its apps, as in the window (updater.js). it prints ok and then the ones picked, one a line, or nothing when
# it's called off; the list itself is drawn on the terminal
modules_pick() {
  local title=$1 key rest id page="" at=0 from=0 note="" drawn=0 on start terminal
  local -a rows picked others
  shift
  on=" $(modules_with "$@" | paste -sd' ' -) " start=$on
  modules_table
  # each page's apps
  local -A apps=([extras]="")
  for id in "${MODULE_IDS[@]}"; do
    if [[ $id == */* ]]; then apps[${id%/*}]+="$id "; fi
  done
  for id in "${MODULE_IDS[@]}"; do
    if [[ $id != */* && -z ${apps[$id]:-} ]]; then apps[extras]+="$id "; fi
  done
  {
    # keys held down aren't shown between two reads, and lines past the edge are cut. all of it is back as it was
    # however this ends, and ctrl+c does end it: bash has a <(…) like the one this runs in ignore that otherwise, so
    # the list would go on after the script, and take what's typed next
    terminal=$(stty -g)
    # shellcheck disable=SC2064 # the terminal as it is now
    trap "stty $terminal </dev/tty; printf '\\033[?25h\\033[?7h' >/dev/tty" EXIT
    trap 'exit 130' INT
    stty -echo
    printf '\033[?25l\033[?7l\n'
    while :; do
      rows=()
      if [[ -n $page ]]; then
        read -ra rows <<<"${apps[$page]}"
      else
        for id in "${MODULE_IDS[@]}"; do if [[ -n ${apps[$id]:-} ]]; then rows+=("$id"); fi; done
        rows+=(extras apply)
      fi
      modules_pick_draw
      IFS= read -rsn1 key || key=q
      if [[ $key == $'\033' ]]; then
        rest=""
        read -rsn2 -t 0.1 rest || true
        case $rest in
          '[A' | OA) key=k ;; '[B' | OB) key=j ;; '[C' | OC) key=l ;; '[D' | OD) key=h ;;
          "") if [[ -n $page ]]; then key=h; else key=q; fi ;;
          *) key=- ;;
        esac
      fi
      id=${rows[at]}
      # what a key does depends on the row: enter and space turn an app over, and on the first page enter opens
      case $key in
        '') if [[ -n $page ]]; then key=turn; elif [[ $id == apply ]]; then break; else key=l; fi ;;
        ' ') if [[ $id == extras ]]; then key=l; elif [[ $id != apply ]]; then key=turn; fi ;;
      esac
      case $key in
        k) at=$(((at + ${#rows[@]} - 1) % ${#rows[@]})) ;;
        j) at=$(((at + 1) % ${#rows[@]})) ;;
        l) if [[ -z $page && $id != apply ]]; then page=$id from=$at at=0; fi ;;
        h) if [[ -n $page ]]; then page="" at=$from; fi ;;
        turn) modules_pick_turn "$id" ;;
        a)
          note=""
          if [[ $(wc -w <<<"$on") == "${#MODULE_IDS[@]}" ]]; then on=" "; else on=" ${MODULE_IDS[*]} "; fi
          ;;
        q) on=cancel && break ;;
      esac
    done
    echo
  } </dev/tty >/dev/tty
  [[ $on != cancel ]] || return 0
  echo ok
  # shellcheck disable=SC2086 # the ids are words
  modules_with $on
}

# modules_pick_turn <module|part>: turns it over in modules_pick's on, with what that brings or takes along, which note
# says. a module that's partly on gets the rest
modules_pick_turn() {
  local are="they're" need=need
  note=""
  if [[ $on == *" $1 "* ]] && modules_all_of "$1" "$on"; then
    mapfile -t picked < <(modules_without "$on" "$1")
    modules_pick_others off "$1" "$on" "${picked[*]}"
    if ((${#others[@]} == 1)); then are="it's" need=needs; fi
    if ((${#others[@]})); then note="$(module_names "${others[@]}") $need ${MODULE_NAME[$1]}, so $are off too."; fi
  else
    # shellcheck disable=SC2046,SC2086 # the ids are words
    mapfile -t picked < <(modules_with $on $(module_whole "$1"))
    modules_pick_others on "$1" "${picked[*]}" "$on"
    if ((${#others[@]} == 1)); then are="it's"; fi
    if ((${#others[@]})); then note="${MODULE_NAME[$1]} needs $(module_names "${others[@]}"), so $are on too."; fi
  fi
  on=" ${picked[*]} "
}

# modules_pick_others <on|off> <id> <more> <fewer>: in others, what turning that one on or off changed beside it:
# what one set has and the other doesn't, without it, its own module and its own parts
modules_pick_others() {
  local id
  local -a left=() fewer
  read -ra fewer <<<"$4"
  while read -r id; do
    if [[ -n $id && $id != "$2"/* && $id != "${2%/*}" ]]; then left+=("$id"); fi
  done < <(modules_minus "$3" "${fewer[@]}" "$2")
  mapfile -t others < <(modules_said "$1" "${left[@]}")
}

# modules_pick_draw: the page modules_pick is on, over the one it drew last, in one go so it doesn't flicker. every line
# is cut to the terminal's width, and there are no more of them than it has rows, as the next drawing would be in the
# wrong place otherwise
modules_pick_draw() {
  local width height room first mark=0 row id app text dots pad line change="" dim=$'\033[2m' bold=$'\033[1m' here=$'\033[1;34m' plain=$'\033[0m'
  local dot_on=$'\033[32m●\033[0m' dot_off=$'\033[2m○\033[0m' help
  local -a words names lines=() full
  read -r height width < <(stty size 2>/dev/null </dev/tty) || true
  if [[ ! ${width:-} =~ ^[1-9][0-9]*$ ]]; then width=80; fi
  if [[ ! ${height:-} =~ ^[1-9][0-9]*$ ]]; then height=24; fi
  # add <style> <text>: one line
  add() { text=$2 lines+=("${text:+$1${text:0:width - 1}$plain}"); }

  if [[ -z $page ]]; then
    add "$bold" "$title"
    add "$dim" "The terminal, Neovim, Firefox and git are always there."
    help="↑↓ move   enter open   space on or off   a all   q cancel"
  else
    add "$bold" "$([[ $page == extras ]] && echo Extras || echo "${MODULE_NAME[$page]}")"
    help="↑↓ move   space on or off   ← back"
  fi
  add "" ""
  for row in "${!rows[@]}"; do
    id=${rows[row]} line="  " names=() dots="" pad=""
    if [[ $id == apply ]]; then add "" ""; fi
    if ((row == at)); then line="$here❯ " mark=${#lines[@]}; fi
    if [[ $id == apply ]]; then
      lines+=("${line}Apply$plain")
      continue
    fi
    if [[ -n $page ]]; then
      if [[ $on == *" $id "* ]]; then dots=$dot_on; else dots=$dot_off; fi
      printf -v text '%-15s' "${MODULE_NAME[$id]}"
      if ((row == at)); then text=$here$text$plain; fi
      lines+=("$line$plain$dots $text $dim${MODULE_WHAT[$id]:0:width > 21 ? width - 21 : 0}$plain")
      continue
    fi
    read -ra words <<<"${apps[$id]}"
    for app in "${words[@]}"; do
      if [[ $on == *" $app "* ]]; then dots+="$dot_on " names+=("${MODULE_NAME[$app]}"); else dots+="$dot_off "; fi
    done
    printf -v pad '%*s' "$((${#words[@]} < 7 ? (7 - ${#words[@]}) * 2 : 0))" ""
    # only the row you're on says which are on, so the rest is quiet
    text=""
    if ((row == at)); then
      if ((${#names[@]})); then text=$(and_list "${names[@]}"); else text="None"; fi
    fi
    if [[ $id == extras ]]; then app=Extras; else app=${MODULE_NAME[$id]}; fi
    printf -v app '%-15s' "$app"
    lines+=("$line$app$plain $dots$pad$dim${text:0:width > 33 ? width - 33 : 0}$plain")
  done

  # what it comes to so far, and why something came along
  # shellcheck disable=SC2086 # the ids are words
  mapfile -t words < <(modules_minus "$on" $start)
  # shellcheck disable=SC2086
  mapfile -t names < <(modules_minus "$start" $on)
  if [[ -n ${words[*]} ]]; then change="Turns on $(modules_say on "${words[@]}"). "; fi
  if [[ -n ${names[*]} ]]; then change+="Turns off $(modules_say off "${names[@]}")."; fi
  add "" ""
  add "" "$change"
  add "$dim" "$note"
  add "" ""
  add "$dim" "$help"

  # where it doesn't all fit, it goes without the empty lines, and then it's what's around the row you're on
  room=$((height > 1 ? height - 1 : 1))
  if ((${#lines[@]} > room)); then
    full=("${lines[@]}") lines=() first=$mark
    for row in "${!full[@]}"; do
      if ((row == first)); then mark=${#lines[@]}; fi
      if [[ -n ${full[row]} ]]; then lines+=("${full[row]}"); fi
    done
    first=$((mark - room / 2))
    if ((first > ${#lines[@]} - room)); then first=$((${#lines[@]} - room)); fi
    if ((first < 0)); then first=0; fi
    lines=("${lines[@]:first:room}")
  fi
  # a terminal made smaller since has only its own rows to go up
  if ((drawn > room)); then drawn=$room; fi
  printf -v line '%s\033[K\n' "${lines[@]}"
  if ((drawn)); then printf '\r\033[%dA' "$drawn"; fi
  printf '%s\033[J' "$line"
  drawn=${#lines[@]}
}
