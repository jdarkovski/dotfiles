# lib.sh: helpers for install.sh, update.sh, uninstall.sh and every step file
# shellcheck shell=bash

DOTFILES=$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd -P)
TODOS=()
# the step files check this, to tell a lib.sh as new as they are from an older one an update still has
# in memory (shared/platform.sh)
# shellcheck disable=SC2034
DOT_LIB=2
# what the steps install is on PATH for the steps after them, in ~/.zshenv's order; on macos homebrew's
# programs come next, with .net 10, which it keeps in a folder of its own, and homebrew sends nothing
# home, gives no tips and asks nothing mid-run
homebrew=""
if [[ $(uname -s) == Darwin ]]; then
  homebrew=/opt/homebrew/bin:/opt/homebrew/sbin:/opt/homebrew/opt/dotnet@10/bin:
  export HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_ENV_HINTS=1 HOMEBREW_NO_ASK=1
fi
export PATH=$HOME/.local/bin:${XDG_DATA_HOME:-$HOME/.local/share}/mise/shims:${CARGO_HOME:-$HOME/.cargo}/bin:$homebrew$PATH
unset homebrew
# the unity cli the steps run sends nothing home, even before you log in again for ~/.zshenv's settings
export UNITY_NO_CLI_INVOKED_TELEMETRY=1 UNITY_NO_CRASH_REPORT=1 UNITY_NO_AGENT_HINTS=1 UNITY_NO_UPDATE_CHECK=1

# progress <word> [text]: a line for the update window and the icon in gnome's top bar, when an update runs
# (update_mark names the file); progress.js, in the icon's folder, reads them
PROGRESS=""
progress() {
  local text=${2:-}
  [[ -n $PROGRESS ]] || return 0
  # a line each, and no reason to stop: the folder it's in goes when you log out, as from a server
  { printf '%s\t%s\n' "$1" "${text//$'\n'/ }" >>"$PROGRESS"; } 2>/dev/null || true
}

say() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() {
  printf '\033[1;33mwarning:\033[0m %s\n' "$*" >&2
  progress warn "$*"
}
die() {
  progress error "$*"
  printf '\033[1;31merror:\033[0m %s\n' "$*" >&2
  exit 1
}
have() { command -v "$1" >/dev/null 2>&1; }

# as_root <cmd...>: runs a command as root, through sudo unless we already are root
as_root() {
  if ((EUID == 0)); then "$@"; else ask_sudo "$@"; fi
}

# ask_sudo <args...>: sudo, with its password from the update window's program, DOT_ASKPASS, when that runs
# this, and from the terminal otherwise
ask_sudo() {
  if [[ -n ${DOT_ASKPASS:-} ]]; then SUDO_ASKPASS=$DOT_ASKPASS sudo -A "$@"; else sudo "$@"; fi
}

# need_bash "$@": these scripts need bash 4 or newer; macos has 3.2, so there a script hands itself to
# homebrew's bash, after installing homebrew and that bash where they're missing
need_bash() {
  if ((BASH_VERSINFO[0] >= 4)); then return 0; fi
  [[ $(os_id) == macos ]] || die "this needs bash 4 or newer, and this is bash $BASH_VERSION"
  brew_bootstrap
  exec "${DOT_BREW_BASH:-/opt/homebrew/bin/bash}" "$0" "$@"
}

# brew_bootstrap: homebrew, which brings apple's command line tools with it, and homebrew's bash; this
# runs in bash 3.2, so it's written for it
brew_bootstrap() {
  local brew=/opt/homebrew/bin/brew
  if [[ ! -x $brew ]]; then
    say "installing homebrew"
    sudo -v || die "installing homebrew needs sudo"
    NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" ||
      die "homebrew's installer failed"
  fi
  if [[ ! -x /opt/homebrew/bin/bash ]]; then
    say "installing a newer bash"
    "$brew" install bash || die "couldn't install bash"
  fi
}

# keep_sudo: asks for the sudo password once and keeps it fresh until the script ends. where sudo wants
# no password nothing is asked: the newer sudo won't check one without a terminal to type it at
keep_sudo() {
  ((EUID == 0)) && return 0
  sudo -n true 2>/dev/null || ask_sudo -v || die "the system steps need sudo"
  # its output goes nowhere, so a piped run ends when the script does
  (while kill -0 "$$" 2>/dev/null; do
    sudo -n true 2>/dev/null
    sleep 50
  done) >/dev/null 2>&1 &
}

# list <file>: the items of a list file: no comments, no blank lines, no padding
list() {
  sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$1"
}

# tty_ok: true when there is a terminal to ask questions on
tty_ok() { { true </dev/tty; } 2>/dev/null; }

# ask <var> <prompt> [default]: reads an answer from the terminal; without one, takes the default
ask() {
  local reply=""
  if tty_ok; then read -r -p "$2${3:+ [$3]}: " reply </dev/tty || reply=""; fi
  printf -v "$1" '%s' "${reply:-${3:-}}"
}

# quiet <cmd...>: runs a command without its chatter; when it fails, shows everything it printed
quiet() {
  local out status=0
  out=$("$@" 2>&1 </dev/null) || status=$?
  if ((status)); then printf '%s\n' "$out" >&2; fi
  return "$status"
}

# todo <msg>: a step only you can do, listed at the end of the run
todo() {
  TODOS+=("$*")
  progress todo "$*"
}
todo_print() {
  ((${#TODOS[@]})) || return 0
  printf '\n\033[1mLeft for you:\033[0m\n'
  printf '  - %s\n' "${TODOS[@]}"
}

# os_id: fedora, ubuntu, macos or unknown; DOT_OS, which the tests set, stands in for the real one
os_id() {
  local id=""
  if [[ -n ${DOT_OS:-} ]]; then
    echo "$DOT_OS"
    return
  fi
  if [[ $(uname -s) == Darwin ]]; then
    echo macos
    return
  fi
  # shellcheck source=/dev/null
  if [[ -r /etc/os-release ]]; then id=$(. /etc/os-release && echo "${ID:-}"); fi
  case $id in
    fedora | ubuntu) echo "$id" ;;
    *) echo unknown ;;
  esac
}

# gh_release <owner/repo> [tag]: the release with that tag, or else the latest, as json
gh_release() {
  local path=releases/latest
  if [[ -n ${2:-} ]]; then path=releases/tags/$2; fi
  if have gh && gh auth status >/dev/null 2>&1; then
    gh api "repos/$1/$path"
  else
    curl -fsSL "https://api.github.com/repos/$1/$path"
  fi
}

# gh_tag <owner/repo>: the latest release's tag
gh_tag() { gh_release "$1" | jq -r '.tag_name // empty'; }

# gh_asset <owner/repo> <regex> [tag]: the download url of the first matching asset of the release with
# that tag, or else of the latest
gh_asset() {
  gh_release "$1" "${3:-}" | jq -r --arg re "$2" '[.assets[] | select(.name | test($re))][0].browser_download_url // empty'
}

# fetch <url> <dest>: downloads to dest.part and moves it into place only once it's complete
fetch() {
  rm -f "$2.part"
  if curl -fsSL --retry 2 -o "$2.part" "$1" && [[ -s $2.part ]]; then
    mv -f "$2.part" "$2"
  else
    rm -f "$2.part"
    return 1
  fi
}

# load_steps <os>: sources the shared steps and the os's own steps (they only define functions)
load_steps() {
  local f
  for f in "$DOTFILES"/shared/*.sh "$DOTFILES/$1"/*.sh; do
    if [[ -e $f ]]; then
      # shellcheck source=/dev/null
      source "$f"
    fi
  done
}

# home_roots: the folders of stow packages this os links: home/, which every os links, then its own,
# <os>/home/
home_roots() {
  local own
  own=$DOTFILES/$(os_id)/home
  echo "$DOTFILES/home"
  if [[ -d $own ]]; then echo "$own"; fi
}

# packages <root>: the stow packages in a root; of home/'s, which every os shares, an os with a home.txt
# links only the ones it lists
packages() {
  local d only
  only=$DOTFILES/$(os_id)/home.txt
  if [[ $1 == "$DOTFILES/home" && -f $only ]]; then
    while read -r d; do
      if [[ -d $1/$d ]]; then echo "$d"; fi
    done < <(list "$only")
    return 0
  fi
  for d in "$1"/*/; do
    if [[ -d $d ]]; then basename "$d"; fi
  done
}

# package_files <root> <pkg>: every file a package links, relative to home; finder's .DS_Store isn't one
package_files() {
  (cd "$1/$2" && find . \( -type f -o -type l \) ! -name .DS_Store | sed 's|^\./||')
}

# package_dirs <root> <pkg>: every folder a package's files sit in, relative to home
package_dirs() {
  (cd "$1/$2" && find . -mindepth 1 -type d | sed 's|^\./||')
}

# link_dest <link>: the path a link names, made absolute and with its .. folded, there or not
link_dest() {
  local text dir part out=""
  local -a parts
  text=$(readlink "$1") || return 1
  if [[ $text != /* ]]; then
    dir=$(cd "$(dirname "$1")" && pwd -P) || return 1
    text=$dir/$text
  fi
  IFS=/ read -ra parts <<<"$text"
  for part in "${parts[@]}"; do
    case $part in
      "" | .) ;;
      ..) out=${out%/*} ;;
      *) out+=/$part ;;
    esac
  done
  printf '%s\n' "${out:-/}"
}

# prune_links: the links into the dotfiles that name a file no longer there, as a package moved to
# another folder leaves behind; stow stops at one, as it isn't from the folder stow is linking
prune_links() {
  local root pkg rel target
  while IFS= read -r root; do
    while IFS= read -r pkg; do
      while IFS= read -r rel; do
        target=$HOME/$rel
        if [[ -L $target && ! -e $target && $(link_dest "$target") == "$DOTFILES"/* ]]; then
          say "removing a stale link, $target"
          rm -f "$target"
        fi
      done < <(package_files "$root" "$pkg")
    done < <(packages "$root")
  done < <(home_roots)
}

# link_home: links every package of every root into ~, moving anything in the way to <file>.bak first
link_home() {
  local root pkg rel target bak foreign=""
  local -a roots pkgs
  mapfile -t roots < <(home_roots)
  prune_links
  # a folder linked in from elsewhere, like another dotfiles setup, would have its files moved aside in
  # that other tree before stow refuses it, so stop before anything moves, and name every such folder
  for root in "${roots[@]}"; do
    while IFS= read -r pkg; do
      while IFS= read -r rel; do
        target=$HOME/$rel
        if [[ -L $target && $(readlink -f "$target") != "$DOTFILES"/* && $foreign != *"  $target is "* ]]; then
          foreign+="  $target is a link to $(readlink -f "$target")"$'\n'
        fi
      done < <(package_dirs "$root" "$pkg")
    done < <(packages "$root")
  done
  if [[ -n $foreign ]]; then
    die "these folders are links to somewhere else:"$'\n'"${foreign}move them aside, then run dot install again"
  fi
  for root in "${roots[@]}"; do
    while IFS= read -r pkg; do
      while IFS= read -r rel; do
        target=$HOME/$rel
        if [[ -e $target || -L $target ]] && [[ $(readlink -f "$target") != "$(readlink -f "$root/$pkg/$rel")" ]]; then
          # an earlier backup stays as it is; a newer one goes beside it
          bak=$target.bak
          if [[ -e $bak || -L $bak ]]; then bak=$target.bak.$(date +%Y%m%d%H%M%S); fi
          say "moving $target aside to $bak"
          mv "$target" "$bak"
        fi
      done < <(package_files "$root" "$pkg")
    done < <(packages "$root")
  done
  for root in "${roots[@]}"; do
    mapfile -t pkgs < <(packages "$root")
    ((${#pkgs[@]})) || continue
    stow --no-folding --restow --ignore='\.DS_Store' -d "$root" -t "$HOME" "${pkgs[@]}"
  done
  mkdir -p "$HOME/.local/bin"
  ln -sfn "$DOTFILES/bin/dot" "$HOME/.local/bin/dot"
}

# pull_dotfiles "$@": the repo's new commits, when it has an upstream to pull from; the scripts running
# are still the ones from before the pull, so after new commits the script starts again as the new one
pull_dotfiles() {
  local before
  if ! git -C "$DOTFILES" rev-parse --abbrev-ref '@{upstream}' >/dev/null 2>&1; then
    warn "the dotfiles have no upstream to pull from, so they stay as they are"
    return 0
  fi
  before=$(git -C "$DOTFILES" rev-parse HEAD)
  say "pulling the dotfiles"
  git -C "$DOTFILES" pull --ff-only
  if [[ $(git -C "$DOTFILES" rev-parse HEAD) != "$before" ]]; then
    say "starting again with the new dotfiles"
    exec "$0" "$@"
  fi
}

# update_mark: a file with this script's pid, there until it ends, so the icon in gnome's top bar knows an
# update is running; starting again as the new script keeps the pid and the file, and an update beside one
# that's still running leaves that one's be
update_mark() {
  local pid="" file
  [[ -n ${XDG_RUNTIME_DIR:-} && -d $XDG_RUNTIME_DIR ]] || return 0
  UPDATE_MARK=$XDG_RUNTIME_DIR/dotfiles-update.pid
  if [[ -f $UPDATE_MARK ]]; then pid=$(<"$UPDATE_MARK"); fi
  if [[ -n $pid && $pid != "$$" ]] && kill -0 "$pid" 2>/dev/null; then return 0; fi
  echo "$$" >"$UPDATE_MARK"
  trap 'rm -f "$UPDATE_MARK"' EXIT
  file=$XDG_RUNTIME_DIR/dotfiles-update.progress
  [[ $pid == "$$" ]] || : >"$file"
  PROGRESS=$file
  progress start "${DOT_ASKPASS:+window}"
}

# run_steps <function|name>...: runs the functions in order, each by its name in the progress
run_steps() {
  local step
  for step; do progress plan "${step#*|}"; done
  for step; do
    progress step "${step#*|}"
    "${step%%|*}"
  done
}

# unlink_home: removes the links and puts the .bak files back
unlink_home() {
  local root pkg rel target
  local -a roots pkgs
  mapfile -t roots < <(home_roots)
  for root in "${roots[@]}"; do
    mapfile -t pkgs < <(packages "$root")
    ((${#pkgs[@]})) || continue
    stow -D --ignore='\.DS_Store' -d "$root" -t "$HOME" "${pkgs[@]}"
  done
  for root in "${roots[@]}"; do
    while IFS= read -r pkg; do
      while IFS= read -r rel; do
        target=$HOME/$rel
        if [[ -e $target.bak && ! -e $target && ! -L $target ]]; then mv "$target.bak" "$target"; fi
      done < <(package_files "$root" "$pkg")
    done < <(packages "$root")
  done
  if [[ -L $HOME/.local/bin/dot ]]; then rm -f "$HOME/.local/bin/dot"; fi
}
