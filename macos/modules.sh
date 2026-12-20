# macos/modules.sh: what macos installs for the modules, how it's taken out, and the steps a change runs
# shellcheck shell=bash

# xcode isn't among these: it's slow to fetch again, and the developer tools may point at it
module_os_items() {
  "$1" "$DOTFILES/macos/formulae.txt" | kind_of formula
  "$1" "$DOTFILES/macos/casks.txt" | kind_of cask
  "$1" "$DOTFILES/macos/releases.txt" | cut -d' ' -f3- | kind_of app
}

module_os_item_here() {
  case $1 in
    formula | cask) [[ -z $(brew_missing "$1" "$2") ]] ;;
    app) [[ -d $APPS/$2.app ]] ;;
    *) return 1 ;;
  esac
}

module_os_item_name() { echo "$2"; }

# module_os_goes: the items on its input without the formulae that something homebrew has still needs
module_os_goes() {
  local line name goes
  local -a formulae=()
  while IFS= read -r line; do
    if [[ $line == formula$'\t'* ]]; then formulae+=("${line#*$'\t'}"); else printf '%s\n' "$line"; fi
  done
  ((${#formulae[@]})) || return 0
  # brew names what needs one without its tap
  goes=$(modules_unneeded module_formula_needers "${formulae[@]##*/}")
  for name in "${formulae[@]}"; do
    if grep -qxF -- "${name##*/}" <<<"$goes"; then printf 'formula\t%s\n' "$name"; fi
  done
}

# module_formula_needers <formula>: the installed ones that need it
module_formula_needers() {
  local all
  all=$(brew uses --installed "$1" 2>/dev/null </dev/null) || return 1
  awk -F/ '{ print $NF }' <<<"$all"
}

# module_os_remove <"kind<tab>name">...: the formulae go in one go, as homebrew refuses one that another needs
# unless that one goes with it
module_os_remove() {
  local line kind name
  local -a formulae=()
  for line; do
    kind=${line%%$'\t'*} name=${line#*$'\t'}
    case $kind in
      formula) formulae+=("$name") ;;
      cask | app)
        say "removing $name"
        if [[ $kind == cask ]]; then
          quiet brew uninstall --cask "$name"
        else
          as_root rm -rf "${APPS:?}/$name.app"
        fi || { warn "couldn't remove $name"; continue; }
        installed_forget "$kind" "$name"
        ;;
    esac
  done
  ((${#formulae[@]})) || return 0
  say "removing ${formulae[*]}"
  if quiet brew uninstall --formula "${formulae[@]}"; then
    for name in "${formulae[@]}"; do installed_forget formula "$name"; done
  else
    warn "couldn't remove ${formulae[*]}"
  fi
}

# modules_before: what a module set up, undone while its links and programs are still there. unity opens scripts in
# vscodium, so it has its own editor back when either goes, and neovim uses the debugger that vscodium brings, so that
# goes with the last of the two
modules_before() {
  local id want=" ${MODULES_WANT[*]} "
  for id in $MODULES_REMOVED; do
    case $id in
      programming/vscodium)
        if [[ $want == *" game-dev/unity "* ]]; then unity_uninstall programming/vscodium; fi
        if [[ $want != *" programming/languages "* ]]; then vscodium_uninstall; fi
        ;;
      programming/languages)
        if [[ $want != *" programming/vscodium "* ]]; then vscodium_uninstall; fi
        if [[ -d $APPS/Xcode.app ]]; then todo "Xcode stays; if you don't want it, put it in the Trash yourself"; fi
        ;;
      game-dev/godot) godot_uninstall ;;
      game-dev/unity) unity_uninstall ;;
      look)
        bar_uninstall
        defaults_reset
        ;;
    esac
  done
}

# modules_after: the languages nothing uses now; a version one of your projects asks for stays
modules_after() {
  if module_changed programming/languages && ! module_on programming/languages; then
    say "removing the languages nothing uses"
    mise prune --tools --yes node bun go java kotlin zig zls || warn "mise couldn't remove the languages"
  fi
}

modules_system() {
  system_taps
  system_formulae
  system_casks
  system_appstore
  xcode_setup
}

os_modules() {
  local -a steps=()
  if [[ -n ${MODULES_REMOVED// /} ]]; then steps+=("modules_before|Undoing settings"); fi
  steps+=("modules_switch|Your choice")
  if [[ -n $(modules_gone "${MODULES_WANT[@]}") ]]; then steps+=("modules_remove|Uninstalling"); fi
  if [[ -n ${MODULES_ADDED// /} ]]; then
    steps+=("modules_system|Homebrew's apps" "apps_releases|Apps")
  fi
  steps+=("link_home|Your settings")
  if [[ -n ${MODULES_REMOVED// /} ]]; then steps+=("modules_after|Tidying up"); fi
  mapfile -t -O "${#steps[@]}" steps < <(modules_steps \
    "toolchains_install|Programming tools|programming/languages" \
    "podman_machine|Podman|programming/languages" \
    "neovim_install|Neovim|programming/languages" \
    "vscodium_install|VSCodium|programming/vscodium game-dev claude" \
    "godot_install|Godot|game-dev/godot" \
    "unity_install|Unity|game-dev/unity programming/vscodium" \
    "unreal_install|Unreal Engine|game-dev/unreal" \
    "claude_install|Claude Code|claude programming/chromium game-dev creative/blender" \
    "look_install|Desktop look|look" \
    "llm_install|Local AI|local-ai")
  run_steps "${steps[@]}"
}

# look_install: the settings, dock and bar of the desktop look alone, as the other settings may have been
# changed by you since install
look_install() {
  local tmp
  tmp=$(mktemp)
  list_of look "$DOTFILES/macos/defaults.txt" >"$tmp"
  defaults_apply "$tmp"
  rm -f "$tmp"
  dock_apply
  bar_install
}
