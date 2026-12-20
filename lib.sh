# lib.sh: helpers for install.sh, update.sh, uninstall.sh and every step file
# shellcheck shell=bash

DOTFILES=$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd -P)
TODOS=()
# the step files check this, to tell a lib.sh as new as they are from an older one an update still has
# in memory (shared/platform.sh)
# shellcheck disable=SC2034
DOT_LIB=3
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

# modules_file: the modules that are on here, one a line (shared/modules.txt names them all)
modules_file() { printf '%s\n' "${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles/modules"; }

# modules_on: the modules that are on, and their parts, in modules.txt's order. where none were picked, as on
# ubuntu server, which has none of their apps, and on a computer from before there were modules, that's all but
# the ones you have to pick yourself. a module that's saved has all its parts on, and a part has its module on
modules_on() {
  local os file="" column=4
  os=$(os_id)
  if [[ $os == macos ]]; then column=5; fi
  if [[ $os == fedora || $os == macos ]] && [[ -f $(modules_file) ]]; then file=$(modules_file); fi
  awk -F'|' -v column="$column" -v file="$file" '
    BEGIN {
      if (file != "") while ((getline line < file) > 0) {
        sub(/#.*/, "", line); gsub(/[ \t]/, "", line)
        if (line != "") saved[line] = 1
      }
    }
    /^#/ || $column == "" { next }
    {
      module = $1; sub(/\/.*/, "", module); ids[++n] = $1
      if (file == "" ? $NF != "pick" : ($1 in saved) || (module in saved)) on[$1] = on[module] = 1
    }
    END { for (i = 1; i <= n; i++) if (ids[i] in on) print ids[i] }
  ' "$DOTFILES/shared/modules.txt"
}

# module_on <module|part>: true while it's on, as a module is while any of its parts is
module_on() { grep -qxF -- "$1" <<<"$(modules_on)"; }

# for_module <module|part> <cmd...>: runs the command while the module is on
for_module() {
  local module=$1
  shift
  if module_on "$module"; then "$@"; fi
}

# list <file>: the items of a list file: no comments, no blank lines, no padding, and without the ones whose
# modules, the @tags that end a line, are all off
list() { list_items on "$1"; }

# list_off <file>: the items list leaves out
list_off() { list_items off "$1"; }

# list_of <module> <file>: the items that belong to a module, on or off
list_of() {
  sed -e 's/#.*//' "$2" | sed -nE "\\%[[:space:]]@$1([[:space:]]|\$)%{
    s%([[:space:]]+@!?[a-z][a-z/-]*)+[[:space:]]*\$%%
    p
  }"
}

list_items() {
  local items
  items=$(sed -e 's/#.*//' -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$2")
  if [[ $items != *" @"* ]]; then
    if [[ $1 == on && -n $items ]]; then printf '%s\n' "$items"; fi
    return 0
  fi
  awk -v want="$1" -v on=" $(modules_on | tr '\n' ' ')" '{
    tagged = 0; keep = 0
    while (match($0, /[ \t]+@!?[a-z][a-z\/-]*$/)) {
      tag = substr($0, RSTART, RLENGTH); $0 = substr($0, 1, RSTART - 1)
      sub(/^[ \t]+@/, "", tag); tagged = 1
      if (substr(tag, 1, 1) == "!") { if (!index(on, " " substr(tag, 2) " ")) keep = 1 }
      else if (index(on, " " tag " ")) keep = 1
    }
    if (!tagged) keep = 1
    if (keep == (want == "on")) print
  }' <<<"$items"
}

# tty_ok: true when there is a terminal to ask questions on
tty_ok() { { true </dev/tty; } 2>/dev/null; }

# ask <var> <prompt> [default]: reads an answer from the terminal; without one, takes the default. its own
# variable has a name no caller uses: with the same one, the answer would stay in here
ask() {
  local ask_typed=""
  if tty_ok; then read -r -p "$2${3:+ [$3]}: " ask_typed </dev/tty || ask_typed=""; fi
  printf -v "$1" '%s' "${ask_typed:-${3:-}}"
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
# links only the ones it lists, and elsewhere the ones whose modules are off stay out
packages() {
  local d only
  only=$DOTFILES/$(os_id)/home.txt
  if [[ $1 == "$DOTFILES/home" && -f $only ]]; then
    while read -r d; do
      if [[ -d $1/$d ]]; then echo "$d"; fi
    done < <(list "$only")
    return 0
  fi
  only=$(list_off "$DOTFILES/shared/home-modules.txt")
  for d in "$1"/*/; do
    d=$(basename "$d")
    if [[ -d $1/$d ]] && ! grep -qxF "$d" <<<"$only"; then echo "$d"; fi
  done
}

# packages_off <root>: the ones in a root whose modules are off
packages_off() {
  local d
  [[ ! -f $DOTFILES/$(os_id)/home.txt ]] || return 0
  while read -r d; do
    if [[ -n $d && -d $1/$d ]]; then echo "$d"; fi
  done <<<"$(list_off "$DOTFILES/shared/home-modules.txt")"
}

# package_files <root> <pkg>: every file a package links, relative to home; finder's .DS_Store isn't one, nor is
# the owner's CLAUDE.md on someone else's computer
package_files() {
  (cd "$1/$2" && find . \( -type f -o -type l \) ! -name .DS_Store | sed 's|^\./||') |
    if yours; then cat; else awk '$0 != ".claude/CLAUDE.md"'; fi
}

# yours: true when the repo these dotfiles came from is your own, as whoever gh is signed in as owns it. its
# CLAUDE.md is how its owner wants claude to work, so it's linked only then; one that's linked already stays
# so, with no need to ask. link_home and unlink_home ask first, and the answer holds from then on
yours() {
  local file=$HOME/.claude/CLAUDE.md origin owner login
  if [[ -z ${DOT_YOURS:-} ]]; then
    DOT_YOURS=no
    if [[ -L $file && $(link_dest "$file") == "$DOTFILES"/* ]]; then
      DOT_YOURS=yes
    elif have gh && origin=$(git -C "$DOTFILES" remote get-url origin 2>/dev/null) && [[ $origin == *github.com[:/]*/* ]]; then
      owner=${origin#*github.com[:/]}
      login=$(gh api user --jq .login 2>/dev/null </dev/null) || login=""
      if [[ -n $login && $(tr '[:upper:]' '[:lower:]' <<<"$login") == "$(tr '[:upper:]' '[:lower:]' <<<"${owner%%/*}")" ]]; then
        DOT_YOURS=yes
      fi
    fi
  fi
  [[ $DOT_YOURS == yes ]]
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
  local -a roots pkgs ignore=(--ignore='\.DS_Store')
  mapfile -t roots < <(home_roots)
  yours || ignore+=(--ignore='\.claude/CLAUDE\.md')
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
  # first out with the modules that are off, as one's file may be where another's goes
  unlink_packages packages_off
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
    stow --no-folding --restow "${ignore[@]}" -d "$root" -t "$HOME" "${pkgs[@]}"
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

# update_runs: true while another dot update, install or modules is at work
update_runs() {
  local mark=${XDG_RUNTIME_DIR:-/nowhere}/dotfiles-update.pid pid
  [[ -f $mark ]] || return 1
  pid=$(<"$mark")
  [[ -n $pid && $pid != "$$" ]] && kill -0 "$pid" 2>/dev/null
}

# run_steps <function|name[|module]>...: runs the functions in order, each by its name in the progress; one that
# belongs to a module runs while that's on
run_steps() {
  local step fn name module
  local -a steps=()
  for step; do
    IFS='|' read -r fn name module <<<"$step"
    if [[ -n $module ]] && ! module_on "$module"; then continue; fi
    steps+=("$fn|$name")
    progress plan "$name"
  done
  for step in "${steps[@]}"; do
    progress step "${step#*|}"
    "${step%%|*}"
  done
}

# unlink_home: removes the links and puts the .bak files back
unlink_home() {
  yours || true
  unlink_packages packages
  if [[ -L $HOME/.local/bin/dot ]]; then rm -f "$HOME/.local/bin/dot"; fi
}

# unlink_packages <packages|packages_off>: removes the links of those packages, and puts back the .bak files
# link_home moved aside for them
unlink_packages() {
  local which=$1 root pkg rel target
  local -a roots pkgs
  mapfile -t roots < <(home_roots)
  for root in "${roots[@]}"; do
    mapfile -t pkgs < <("$which" "$root")
    ((${#pkgs[@]})) || continue
    stow -D --ignore='\.DS_Store' -d "$root" -t "$HOME" "${pkgs[@]}"
  done
  for root in "${roots[@]}"; do
    while IFS= read -r pkg; do
      while IFS= read -r rel; do
        target=$HOME/$rel
        if [[ -e $target.bak && ! -e $target && ! -L $target ]]; then mv "$target.bak" "$target"; fi
      done < <(package_files "$root" "$pkg")
    done < <("$which" "$root")
  done
}
