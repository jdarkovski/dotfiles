# fedora/modules.sh: what fedora installs for the modules, how it's taken out, and the steps a change runs
# shellcheck shell=bash

module_os_items() {
  "$1" "$DOTFILES/fedora/packages.txt" | kind_of rpm
  "$1" "$DOTFILES/fedora/rocm.txt" | kind_of rpm
  "$1" "$DOTFILES/fedora/releases.txt" | awk '{ print $3 }' | kind_of rpm
  "$1" "$DOTFILES/fedora/flatpaks.txt" | kind_of flatpak
  # the ones from extensions.gnome.org; the others are packages
  "$1" "$DOTFILES/fedora/extensions.txt" | { grep -xF -f <(printf '%s\n' "${EGO_EXTENSIONS[@]}") || true; } | kind_of gnome
}

module_os_item_here() {
  case $1 in
    rpm) rpm -q --quiet "$2" ;;
    # one installed for the whole system isn't these dotfiles' doing
    flatpak) flatpak info --user "$2" >/dev/null 2>&1 ;;
    gnome) [[ -d $HOME/.local/share/gnome-shell/extensions/$2 ]] ;;
    *) return 1 ;;
  esac
}

module_os_item_name() {
  local name=""
  if [[ $1 == flatpak ]]; then
    name=$(flatpak list --user --app --columns=application,name 2>/dev/null | awk -F'\t' -v id="$2" '$1 == id { print $2 }')
  elif [[ $1 == gnome ]]; then
    name=$(jq -r '.name // empty' "$HOME/.local/share/gnome-shell/extensions/$2/metadata.json" 2>/dev/null) || name=""
    echo "GNOME extension ${name:-$2}"
    return 0
  else
    name=$(sed -e 's/#.*//' -e 's/[[:space:]]*@.*//' "$DOTFILES/fedora/releases.txt" |
      awk -v pkg="$2" '$3 == pkg { sub(/^[^ ]+ [^ ]+ [^ ]+ /, ""); print }')
  fi
  echo "${name:-$2}"
}

# module_os_remove <"kind<tab>name">...: the packages, flatpaks and gnome extensions
module_os_remove() {
  local line name
  local -a remove=()
  for line; do
    name=${line#*$'\t'}
    case ${line%%$'\t'*} in
      rpm) remove+=("$name") ;;
      gnome)
        say "removing the $(module_os_item_name gnome "$name")"
        if have gsettings && [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then gnome_extensions_off enabled "$name"; fi
        if gnome-extensions uninstall "$name"; then installed_forget gnome "$name"; else warn "couldn't remove $name"; fi
        ;;
      flatpak)
        say "removing $(module_os_item_name flatpak "$name")"
        if flatpak uninstall --user -y --noninteractive "$name"; then
          installed_forget flatpak "$name"
        else
          warn "couldn't remove $name"
        fi
        ;;
    esac
  done
  ((${#remove[@]})) || return 0
  if ! system_mark; then
    warn "dnf couldn't mark the packages that stay, so it removes none"
    return 0
  fi
  say "removing ${remove[*]}"
  if as_root dnf remove -y "${remove[@]}"; then
    for name in "${remove[@]}"; do installed_forget rpm "$name"; done
  else
    warn "couldn't remove ${remove[*]}"
  fi
}

# module_os_goes: the items on its input without the packages that stay, as something you installed, or that's in
# the lists, needs them. what came along for one that goes, and for nothing else, goes with it
module_os_goes() {
  local line
  local -a rpms=()
  while IFS= read -r line; do
    if [[ $line == rpm$'\t'* ]]; then rpms+=("${line#*$'\t'}"); else printf '%s\n' "$line"; fi
  done
  ((${#rpms[@]})) || return 0
  if ! MODULES_KEEP=$(dnf_here repoquery --userinstalled --qf '%{name}\n') || [[ -z $MODULES_KEEP ]]; then
    warn "dnf couldn't say what else needs the packages, so they stay"
    return 0
  fi
  MODULES_KEEP+=$'\n'$(list "$DOTFILES/fedora/packages.txt")
  modules_unneeded module_rpm_needers "${rpms[@]}" | kind_of rpm
}

# module_rpm_needers <package>: the packages to keep that need it, however many others are between them
module_rpm_needers() {
  local all
  all=$(dnf_here repoquery --installed --whatrequires "$1" --recursive --qf '%{name}\n') || return 1
  grep -xF -f <(printf '%s\n' "$MODULES_KEEP") <<<"$all" || true
}

# modules_before: what a module set up, undone while its links and programs are still there
modules_before() {
  local id
  for id in $MODULES_REMOVED; do
    case $id in
      gaming/steam) gaming_uninstall ;;
      game-dev/godot) godot_uninstall ;;
      game-dev/unity) unity_uninstall ;;
      look) gnome_look_uninstall ;;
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

# modules_system: the repos, packages and apps of the modules that are on now
modules_system() {
  system_repos
  system_packages
  system_drivers
}

os_modules() {
  local -a steps=()
  if [[ -n ${MODULES_REMOVED// /} ]]; then steps+=("modules_before|Undoing settings"); fi
  steps+=("modules_switch|Your choice")
  if [[ -n $(modules_gone "${MODULES_WANT[@]}") ]]; then steps+=("modules_remove|Uninstalling"); fi
  if [[ -n ${MODULES_ADDED// /} ]]; then
    steps+=("modules_system|Fedora packages" "apps_modules|Apps")
  fi
  steps+=("link_home|Your settings")
  if [[ -n ${MODULES_REMOVED// /} ]]; then steps+=("modules_after|Tidying up"); fi
  mapfile -t -O "${#steps[@]}" steps < <(modules_steps \
    "toolchains_install|Programming tools|programming/languages" \
    "neovim_install|Neovim|programming/languages" \
    "vscodium_install|VSCodium|programming/vscodium game-dev claude" \
    "godot_install|Godot|game-dev/godot" \
    "unity_install|Unity|game-dev/unity" \
    "unreal_install|Unreal Engine|game-dev/unreal programming/vscodium" \
    "claude_install|Claude Code|claude programming/chromium game-dev creative/blender rattle" \
    "rattle_install|Rattle|rattle" \
    "gnome_look_install|Desktop look|look" \
    "gnome_dev_install|Desktop extensions|game-dev/unity" \
    "gaming_install|Gaming|gaming/steam" \
    "llm_install|Local AI|local-ai")
  run_steps "${steps[@]}"
  if module_changed look; then todo "log out and back in, for the new look"; fi
}
