# tests/test_gaming.sh: fedora's gaming steps: steam-apps, which names steam's games for gnome
# shellcheck shell=bash
# shellcheck disable=SC2016 # a stub's body is expanded when the stub runs
# shellcheck disable=SC2030,SC2031 # each case runs in a subshell of its own, on purpose
# shellcheck source=helpers.sh
source "$(dirname "$0")/helpers.sh"

# steam_apps_home: steam-apps itself, and systemd's folder for the user's units
steam_apps_home() {
  mkdir -p "$HOME/.local/bin" "$HOME/.config/systemd/user/default.target.wants"
  printf '#!/bin/bash\nexit 0\n' >"$HOME/.local/bin/steam-apps"
  chmod +x "$HOME/.local/bin/steam-apps"
}

# links an older layout left, pointing nowhere: systemd still calls the units enabled, so they're
# enabled again, without disable, which would delete the units' own links too
(
  load fedora
  steam_apps_home
  wants=$HOME/.config/systemd/user/default.target.wants
  ln -s "$T/gone/steam-apps.path" "$wants/steam-apps.path"
  ln -s "$T/gone/steam-apps.service" "$wants/steam-apps.service"
  stub systemctl
  gaming_names >/dev/null
  no "dead path link gone" test -L "$wants/steam-apps.path"
  no "dead service link gone" test -L "$wants/steam-apps.service"
  called "systemctl --user enable --now steam-apps.path steam-apps.service"
  not_called "disable"
)
# enabled, with links that lead somewhere: left as it is
(
  load fedora
  steam_apps_home
  wants=$HOME/.config/systemd/user/default.target.wants
  touch "$T/steam-apps.path"
  ln -s "$T/steam-apps.path" "$wants/steam-apps.path"
  stub systemctl
  gaming_names >/dev/null
  ok "live link stays" test -L "$wants/steam-apps.path"
  not_called "enable --now"
)
# not enabled: enabled
(
  load fedora
  steam_apps_home
  stub systemctl '[[ $2 == is-enabled ]] && exit 1; exit 0'
  gaming_names >/dev/null
  called "systemctl --user enable --now steam-apps.path steam-apps.service"
)
