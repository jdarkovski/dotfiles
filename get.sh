#!/usr/bin/env bash
# get.sh: the one line in the readme runs this on a new computer: it installs what a download needs, puts the
# dotfiles in ~/dotfiles and starts their install. run again, it brings that copy up to date and carries on. a
# mac has only bash 3.2 at first, so it's written for that, and all of it is in functions, so half a download
# runs nothing
set -euo pipefail

# where the dotfiles come from; in a fork, put yours here
REPO=jdarkovski/dotfiles

URL=${DOTFILES_URL:-https://github.com/$REPO.git}
DIR=$HOME/dotfiles

say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
die() {
  printf '\033[1;31merror:\033[0m %s\n' "$*" >&2
  exit 1
}

# which_os: fedora, ubuntu, macos or something else
which_os() {
  if [[ $(uname -s) == Darwin ]]; then
    echo macos
  elif [[ -r /etc/os-release ]]; then
    # shellcheck source=/dev/null
    (. /etc/os-release && echo "${ID:-unknown}")
  else
    echo unknown
  fi
}

# get_tools <os>: git, and on fedora gh, which signs in to github; on a mac both come with or through homebrew
get_tools() {
  case $1 in
    fedora)
      if command -v git >/dev/null && command -v gh >/dev/null; then return 0; fi
      say "installing git and gh"
      sudo dnf install -y git gh || die "couldn't install git and gh"
      ;;
    ubuntu)
      if command -v git >/dev/null; then return 0; fi
      say "installing git"
      { sudo apt-get update && sudo apt-get install -y git ca-certificates; } || die "couldn't install git"
      ;;
    macos)
      [[ $(uname -m) == arm64 ]] || die "on a Mac, these dotfiles need Apple silicon"
      # apple's command line tools, which have git, come with homebrew
      if [[ -x /opt/homebrew/bin/brew ]] && xcode-select -p >/dev/null 2>&1; then return 0; fi
      say "installing homebrew"
      sudo -v || die "installing homebrew needs your password"
      NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" ||
        die "homebrew's installer failed"
      ;;
    *) die "these dotfiles support Fedora, macOS and Ubuntu Server" ;;
  esac
}

# repo_of <url>: the owner/repo in an address, over https or ssh, in lower case
repo_of() { printf '%s\n' "$1" | sed -E -e 's|/+$||' -e 's|\.git$||' -e 's|^.*[:/]([^/]+/[^/]+)$|\1|' | tr '[:upper:]' '[:lower:]'; }

# get_dotfiles: a copy in ~/dotfiles, or the one that's there brought up to date; anything else there stays
get_dotfiles() {
  local origin
  if [[ ! -e $DIR && ! -L $DIR ]]; then
    say "downloading the dotfiles to $DIR"
    git clone --quiet "$URL" "$DIR" || die "couldn't download the dotfiles"
    return 0
  fi
  # -C alone would find a repo that ~ itself is in
  if [[ -e $DIR/.git ]]; then origin=$(git -C "$DIR" remote get-url origin 2>/dev/null) || origin=""; else origin=""; fi
  if [[ -z $origin || $(repo_of "$origin") != "$(repo_of "$URL")" ]]; then
    die "$DIR is there already and isn't a copy of $(repo_of "$URL"), so nothing was changed; move it aside, then run this again"
  fi
  say "updating the dotfiles in $DIR"
  git -C "$DIR" pull --quiet --ff-only || say "couldn't update them, so the copy that's there is used"
}

main() {
  ((EUID != 0)) || die "run this as yourself, not as root: it sets up your own home, and asks for sudo when it needs it"
  get_tools "$(which_os)"
  get_dotfiles
  exec "$DIR/install.sh"
}

main "$@"
