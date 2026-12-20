# fedora/gnome.sh: gnome's settings, extensions, dock, variable refresh rate and power mode
# shellcheck shell=bash

# the extensions installed from extensions.gnome.org, which has newer builds than fedora: blur my shell
# rounds the corners of live blur from v76 on; activate window by title, which unity's neovim package
# brings neovim forward with, isn't in fedora at all
EGO_EXTENSIONS=(CoverflowAltTab@palatis.blogspot.com blur-my-shell@aunetx activate-window-by-title@lucaswerkmeister.de)

DRIVE_RULES=${DRIVE_RULES:-/etc/udev/rules.d/90-dotfiles-hidden-drives.rules}

gnome_install() {
  if [[ -z ${DBUS_SESSION_BUS_ADDRESS:-} ]] || ! have gsettings; then
    todo "gnome's settings need the desktop: run dot install again from a terminal on it"
    return 0
  fi
  local uuid
  gnome_drives
  while read -r uuid; do
    ego_install "$uuid" || todo "$uuid didn't install; dot update tries again"
  done < <(ego_wanted)
  for_module look gnome_blur_pipeline
  gnome_settings < <(list "$DOTFILES/fedora/gsettings.txt")
  for_module look gnome_app_folders
  gnome_extensions
  gnome_shortcuts
  gnome_vrr
  gnome_power
}

# settings stay as you left them; only the extensions from extensions.gnome.org are updated
gnome_update() {
  [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] || return 0
  local uuid
  gnome_drives
  while read -r uuid; do ego_install "$uuid" || true; done < <(ego_wanted)
}

# ego_wanted: the extensions from extensions.gnome.org whose modules are on
ego_wanted() {
  local uuid wanted
  wanted=$(list "$DOTFILES/fedora/extensions.txt")
  for uuid in "${EGO_EXTENSIONS[@]}"; do
    if grep -qxF "$uuid" <<<"$wanted"; then echo "$uuid"; fi
  done
}

# gnome_look_install: the desktop look's extensions, settings and app folders alone, as the other settings may
# have been changed by you since install
gnome_look_install() {
  local uuid
  local -a look
  [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] && have gsettings || return 0
  while read -r uuid; do
    ego_install "$uuid" || todo "$uuid didn't install; dot update tries again"
  done < <(ego_wanted)
  gnome_blur_pipeline
  gnome_settings < <(list_of look "$DOTFILES/fedora/gsettings.txt")
  gnome_app_folders
  # one you had turned off yourself is back on too, as that's what you've just asked for
  mapfile -t look < <(list_of look "$DOTFILES/fedora/extensions.txt")
  gnome_extensions_off disabled "${look[@]}"
  gnome_extensions "${look[@]}"
}

# gnome_dev_install: unity's extensions alone, as the others may have been turned off by you since install
gnome_dev_install() {
  local uuid
  local -a dev
  [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] && have gsettings || return 0
  mapfile -t dev < <(list_of game-dev/unity "$DOTFILES/fedora/extensions.txt")
  for uuid in "${dev[@]}"; do ego_install "$uuid" || todo "$uuid didn't install; dot update tries again"; done
  gnome_extensions_off disabled "${dev[@]}"
  gnome_extensions "${dev[@]}"
}

# gnome_look_uninstall: gnome's own look: each of the look's settings that's still as these dotfiles set it is
# reset, its extensions are off, and the app grid has gnome's folders and order again, with any folder you made;
# what you've changed since stays. the extensions these dotfiles installed are uninstalled with the packages
gnome_look_uninstall() {
  local schema=org.gnome.desktop.app-folders
  local -a look yours folders
  [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] && have gsettings || return 0
  say "giving gnome its own look back"
  gnome_settings reset < <(list_of look "$DOTFILES/fedora/gsettings.txt")
  mapfile -t look < <(list_of look "$DOTFILES/fedora/extensions.txt")
  gnome_extensions_off enabled "${look[@]}"
  mapfile -t yours < <(gnome_items $schema folder-children | grep -vxF -f <(gnome_folder_ids) || true)
  gsettings reset $schema folder-children
  if ((${#yours[@]})); then
    mapfile -t folders < <({ gnome_items $schema folder-children; printf '%s\n' "${yours[@]}"; } | awk '!seen[$0]++')
    gsettings set $schema folder-children "$(strv "${folders[@]}")"
  fi
  gsettings reset org.gnome.shell app-picker-layout
}

# gnome_uninstall: these dotfiles' own extension off, with the empty folder its links leave, which gnome
# would warn about, and what its last check found; the other extensions stay
gnome_uninstall() {
  local uuid=dotfiles-updates@dotfiles
  if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] && have gsettings; then gnome_extensions_off enabled "$uuid"; fi
  if [[ -e $DRIVE_RULES ]]; then
    as_root rm -f "$DRIVE_RULES"
    as_root udevadm control --reload || true
  fi
  rmdir "$HOME/.local/share/gnome-shell/extensions/$uuid" 2>/dev/null || true
  rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/dotfiles-updates"
}

# gnome_extensions_off <enabled|disabled> <uuid>...: those extensions out of gnome's list of the ones that are
# on, or of the ones kept off. gnome-extensions disable would put them in the second, which wins over the first
gnome_extensions_off() {
  local which=$1 item
  local -a on=() keep=()
  shift
  mapfile -t on < <(gnome_enabled "$which")
  for item in "${on[@]}"; do [[ " $* " == *" $item "* ]] || keep+=("$item"); done
  if ((${#keep[@]} < ${#on[@]})); then
    gsettings set org.gnome.shell "$which-extensions" "$(strv "${keep[@]}")"
  fi
}

# gnome_enabled [disabled]: the extensions that are on, or kept off, one a line
gnome_enabled() { gnome_items org.gnome.shell "${1:-enabled}-extensions"; }

# gnome_folder_ids: what app-folders.txt's folders go by in gnome's settings, one a line
gnome_folder_ids() { list "$DOTFILES/fedora/app-folders.txt" | sed -nE 's/^\[(.*)\].*/\L\1/p' | tr ' ' '-'; }

# gnome_items <schema> <key>: the items of a setting that's a list, one a line
gnome_items() {
  local current
  current=$(gsettings get "$1" "$2")
  tr -d "[]' " <<<"${current#@as }" | tr , '\n' | sed '/^$/d'
}

# gnome_settings [reset]: the lines of gsettings.txt on its input, each set where it differs, or with reset put
# back to gnome's own where it doesn't; a schema gnome doesn't know yet waits for a re-login
gnome_settings() {
  local schema key value dir
  local -a gs
  while read -r schema key value; do
    # an extension from extensions.gnome.org keeps its schema in its own folder
    gs=(gsettings)
    if ! grep -qxF "$schema" <<<"$(gsettings list-schemas)"; then
      for dir in "$HOME"/.local/share/gnome-shell/extensions/*/schemas; do
        if grep -qxF "$schema" <<<"$(gsettings --schemadir "$dir" list-schemas 2>/dev/null)"; then
          gs=(gsettings --schemadir "$dir")
          break
        fi
      done
      if [[ ${#gs[@]} == 1 ]]; then
        [[ ${1:-} != reset ]] || continue
        warn "gnome doesn't know $schema yet, so its $key waits"
        todo "log out and back in, then run dot install again to set $schema $key"
        continue
      fi
    fi
    if [[ $("${gs[@]}" get "$schema" "$key" </dev/null) == "$value" ]]; then
      if [[ ${1:-} == reset ]]; then "${gs[@]}" reset "$schema" "$key" </dev/null; fi
      continue
    fi
    [[ ${1:-} != reset ]] || continue
    say "setting $schema $key"
    "${gs[@]}" set "$schema" "$key" "$value"
  done
}

# strv <items...>: the items as a string array, as gsettings get prints it
strv() {
  local out="" item
  for item; do out+="${out:+, }'$item'"; done
  if [[ -n $out ]]; then echo "[$out]"; else echo "@as []"; fi
}

# gnome_drives: the drives in hidden-drives.rules neither mounted nor shown; one mounted already is
# unmounted, as it would stay in view until the next login
gnome_drives() {
  local rules=$DOTFILES/fedora/hidden-drives.rules dev
  cmp -s "$rules" "$DRIVE_RULES" && return 0
  say "hiding the Scarlett's Welcome Disk"
  if ! as_root install -D -m 644 "$rules" "$DRIVE_RULES" || ! as_root udevadm control --reload; then
    warn "couldn't hide the Scarlett's Welcome Disk"
    return 0
  fi
  for dev in /dev/disk/by-id/usb-Scarlett_Welcome_Disk_*; do
    [[ -b $dev ]] || continue
    if findmnt --source "$dev" >/dev/null 2>&1; then as_root umount "$dev" || true; fi
    as_root udevadm trigger --action=change "$(readlink -f "$dev")" || true
  done
}

# gnome_app_folders: the folders in app-folders.txt in place of gnome's own (System, Utilities, YaST and
# Pardus), beside any you made, and the grid as one page: the apps on their own and the folders in the
# file's order, then yours, then any app that's in none of them
gnome_app_folders() {
  local schema=org.gnome.desktop.app-folders base=/org/gnome/desktop/app-folders/folders
  local line app name="" cats="" id key value current layout="" i=0
  local -a apps=() loose=() categories=() excluded=() favorites=() ids=() children=() named=()
  local changed=0
  mapfile -t named < <(list "$DOTFILES/fedora/app-folders.txt" | sed -e '/^\[/d' -e 's/$/.desktop/')
  mapfile -t favorites < <(gsettings get org.gnome.shell favorite-apps | tr -d "[]' " | tr , '\n' |
    sed -e '/^$/d' -e '/^@as$/d')
  # a [] at the end closes the last folder
  while read -r line; do
    if [[ $line =~ ^\[(.*)\](.*)$ ]]; then
      if [[ -n $name ]]; then
        id=${name,,}
        id=${id// /-}
        ids+=("$id")
        read -ra categories <<<"$cats"
        excluded=()
        # out of a folder that takes a category: the dock's apps, as they're hidden from the grid, and the
        # apps that have their place by name somewhere else
        if ((${#categories[@]})); then
          excluded=("${favorites[@]}")
          for app in "${named[@]}"; do
            [[ " ${apps[*]} ${excluded[*]} " == *" $app "* ]] || excluded+=("$app")
          done
        fi
        for key in name translate apps categories excluded-apps; do
          case $key in
            name) value="'$name'" ;;
            translate) value=false ;;
            apps) value=$(strv "${apps[@]}") ;;
            categories) value=$(strv "${categories[@]}") ;;
            excluded-apps) value=$(strv "${excluded[@]}") ;;
          esac
          [[ $(gsettings get "$schema.folder:$base/$id/" $key) == "$value" ]] && continue
          gsettings set "$schema.folder:$base/$id/" $key "$value"
          changed=1
        done
      fi
      name=${BASH_REMATCH[1]} cats=${BASH_REMATCH[2]} apps=()
    elif [[ -n $name ]]; then
      apps+=("$line.desktop")
    else
      loose+=("$line.desktop")
    fi
  done < <(list "$DOTFILES/fedora/app-folders.txt"; echo "[]")
  current=$(gsettings get $schema folder-children)
  mapfile -t children < <(tr -d "[]' " <<<"${current#@as }" | tr , '\n' | sed '/^$/d')
  for id in "${children[@]}"; do
    case " ${ids[*]} System Utilities YaST Pardus " in
      *" $id "*) ;;
      *) ids+=("$id") ;;
    esac
  done
  value=$(strv "${ids[@]}")
  if [[ $current != "$value" ]]; then
    gsettings set $schema folder-children "$value"
    changed=1
  fi
  ((changed)) && say "sorting the app grid into folders"
  for id in "${loose[@]}" "${ids[@]}"; do
    layout+="${layout:+, }'$id': <{'position': <$((i++))>}>"
  done
  layout="[{$layout}]"
  [[ $(gsettings get org.gnome.shell app-picker-layout) == "$layout" ]] && return 0
  say "ordering the app grid"
  gsettings set org.gnome.shell app-picker-layout "$layout"
}

# gnome_extensions [uuid]...: those extensions, or every one in extensions.txt, join the ones already on; a new one
# starts at the next login
gnome_extensions() {
  local current uuid have list=""
  local -a on=() wanted=("$@")
  local changed=0
  (($#)) || mapfile -t wanted < <(list "$DOTFILES/fedora/extensions.txt")
  mapfile -t on < <(gnome_enabled)
  for uuid in "${wanted[@]}"; do
    have=0
    for current in "${on[@]}"; do [[ $current == "$uuid" ]] && have=1; done
    if ((!have)); then
      on+=("$uuid")
      changed=1
    fi
  done
  if ((changed)); then
    for uuid in "${on[@]}"; do list+="${list:+, }'$uuid'"; done
    say "turning on gnome extensions"
    gsettings set org.gnome.shell enabled-extensions "[$list]"
  fi
  if [[ $(gsettings get org.gnome.shell disable-user-extensions) != false ]]; then
    gsettings set org.gnome.shell disable-user-extensions false
  fi
}

# gnome_shortcuts: the keyboard shortcuts in shortcuts.txt, as gnome custom shortcuts beside your own
gnome_shortcuts() {
  local schema=org.gnome.settings-daemon.plugins.media-keys
  local base=/org/gnome/settings-daemon/plugins/media-keys/custom-keybindings
  local name keys command path paths key value
  paths=$(gsettings get $schema custom-keybindings)
  while IFS='|' read -r name keys command; do
    path=${name,,}
    path=$base/dotfiles-${path// /-}/
    if [[ $paths != *"'$path'"* ]]; then
      say "adding the $name shortcut, $keys"
      if [[ $paths == *"[]"* ]]; then paths="['$path']"; else paths="${paths%]}, '$path']"; fi
      gsettings set $schema custom-keybindings "$paths"
    fi
    for key in name binding command; do
      case $key in name) value=$name ;; binding) value=$keys ;; command) value=$command ;; esac
      [[ $(gsettings get "$schema.custom-keybinding:$path" $key) == "'$value'" ]] ||
        gsettings set "$schema.custom-keybinding:$path" $key "'$value'"
    done
  done < <(list "$DOTFILES/fedora/shortcuts.txt")
}

# gnome_blur_pipeline: blur my shell's "Apps" pipeline, twice the default blur, for app windows; added
# once, beside the pipelines blur my shell keeps for its other parts
gnome_blur_pipeline() {
  local dir=$HOME/.local/share/gnome-shell/extensions/blur-my-shell@aunetx/schemas
  local key=org.gnome.shell.extensions.blur-my-shell current apps
  [[ -d $dir ]] || return 0
  current=$(gsettings --schemadir "$dir" get $key pipelines) || return 0
  [[ $current == *"'pipeline_apps'"* ]] && return 0
  apps="'pipeline_apps': {'name': <'Apps'>, 'effects': <[<{'type': <'dual_kawase_blur'>, 'id': <'effect_apps_blur'>, 'params': <{'unscaled_radius': <60>, 'brightness': <0.6>}>}>]>}"
  current=${current#@a\{sa\{sv\}\} }
  say "adding a stronger blur for app windows"
  if [[ $current == "{}" ]]; then
    gsettings --schemadir "$dir" set $key pipelines "{$apps}"
  else
    gsettings --schemadir "$dir" set $key pipelines "${current%\}}, $apps}"
  fi
}

# ego_install <uuid>: the newest build of an extension for this gnome, from extensions.gnome.org
ego_install() {
  local uuid=$1 shell info version url have dir tmp new=0
  shell=$(gnome-shell --version)
  shell=${shell//[^0-9.]/}
  shell=${shell%%.*}
  if ! info=$(curl -fsSL "https://extensions.gnome.org/extension-info/?uuid=$uuid&shell_version=$shell"); then
    warn "couldn't ask extensions.gnome.org about $uuid"
    return 1
  fi
  version=$(jq -r '.version // empty' <<<"$info")
  url=$(jq -r '.download_url // empty' <<<"$info")
  if [[ -z $url ]]; then
    warn "$uuid has no build for GNOME $shell yet"
    return 1
  fi
  dir=$HOME/.local/share/gnome-shell/extensions/$uuid
  # one that was here already is yours
  [[ -d $dir ]] || new=1
  have=$(jq -r '.version // empty' "$dir/metadata.json" 2>/dev/null || true)
  [[ $have == "$version" ]] && return 0
  tmp=$(mktemp -d)
  say "installing $uuid $version"
  if ! fetch "https://extensions.gnome.org$url" "$tmp/extension.zip"; then
    warn "couldn't download $uuid"
    rm -rf "$tmp"
    return 1
  fi
  if ! gnome-extensions install --force "$tmp/extension.zip"; then
    warn "couldn't install $uuid"
    rm -rf "$tmp"
    return 1
  fi
  if ((new)); then installed_note gnome "$uuid"; fi
  rm -rf "$tmp"
}

# variable refresh rate on every monitor that offers it
gnome_vrr() {
  local out
  if out=$(python3 -I "$DOTFILES/fedora/vrr.py" 2>&1); then
    [[ $out == "vrr already on" ]] || say "$out"
  else
    warn "couldn't turn on variable refresh rate: $out"
  fi
}

# power_profiles <Get|Set> <property> [value]: reads or sets a property of gnome's power profiles service
power_profiles() {
  gdbus call --system --dest net.hadess.PowerProfiles --object-path /net/hadess/PowerProfiles \
    --method "org.freedesktop.DBus.Properties.$1" net.hadess.PowerProfiles "${@:2}"
}

# the performance power mode, where the machine has one; it stays across reboots
gnome_power() {
  local profiles
  profiles=$(power_profiles Get Profiles 2>/dev/null) || return 0
  [[ $profiles == *"'performance'"* ]] || return 0
  [[ $(power_profiles Get ActiveProfile) == *"'performance'"* ]] && return 0
  say "setting the power mode to performance"
  power_profiles Set ActiveProfile "<'performance'>" >/dev/null
}
