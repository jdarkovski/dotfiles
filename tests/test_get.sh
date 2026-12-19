# tests/test_get.sh: get.sh, the one line that sets up a new computer, and whose computer it is
# shellcheck shell=bash
# shellcheck disable=SC2016 # a stub's body is expanded when the stub runs
# shellcheck source=helpers.sh
source "$(dirname "$0")/helpers.sh"
export GIT_CONFIG_GLOBAL=$T/gitconfig DOT_REMOTE=$T/hub/someone/dotfiles.git
git config --global user.name test
git config --global user.email test@example.invalid
git config --global init.defaultBranch main

# a repo to download whose install says it ran
mkdir -p "$T/work"
git -C "$T/work" init -q
printf '#!/bin/sh\necho "installed $(cat "$(dirname "$0")/version")"\n' >"$T/work/install.sh"
chmod +x "$T/work/install.sh"
echo one >"$T/work/version"
git -C "$T/work" add -A
git -C "$T/work" commit -qm one
git clone -q --bare "$T/work" "$DOT_REMOTE"
stub uname '[[ $1 != -m ]] && echo Linux || echo x86_64'
# as the readme has it, the script comes as bash's argument
get() { DOTFILES_URL=$DOT_REMOTE bash -c "$(cat "$REPO/get.sh")" 2>&1; }

if [[ -r /etc/os-release ]] && grep -qxE 'ID="?(fedora|ubuntu)"?' /etc/os-release; then
  stub gh
  out=$(get)
  [[ $out == *"installed one" ]] || fail "a new computer: $out"
  not_called sudo
  echo two >"$T/work/version"
  git -C "$T/work" commit -qam two
  git -C "$T/work" push -q "$DOT_REMOTE" main
  out=$(get)
  [[ $out == *"installed two" ]] || fail "again: updated first: $out"
  # no update to be had: what's there is used
  mv "$DOT_REMOTE" "$DOT_REMOTE.away"
  out=$(get)
  [[ $out == *"couldn't update"*"installed two" ]] || fail "offline: $out"
  mv "$DOT_REMOTE.away" "$DOT_REMOTE"
  # something else in its place is left alone
  git -C "$HOME/dotfiles" remote set-url origin https://github.com/else/dotfiles.git
  out=$(get) && fail "another repo: it stops"
  [[ $out == *"nothing was changed"* ]] || fail "another repo: $out"
  rm -rf "$HOME/dotfiles"
  mkdir "$HOME/dotfiles"
  echo mine >"$HOME/dotfiles/notes"
  out=$(get) && fail "a folder of yours: it stops"
  eq "and it's as it was" mine "$(cat "$HOME/dotfiles/notes")"
  rm -rf "$HOME/dotfiles"
  # nothing to download: no half of a copy left
  out=$(DOT_REMOTE=$T/nowhere/dotfiles.git get) && fail "no repo: it stops"
  no "nothing left" test -e "$HOME/dotfiles"
fi
# half a script does nothing
out=$(DOTFILES_URL=$DOT_REMOTE bash -c "$(head -c -20 "$REPO/get.sh")" 2>&1) || true
no "half a download runs nothing" test -e "$HOME/dotfiles"

# an address, however it's written, is one repo
eval "$(grep '^repo_of()' "$REPO/get.sh")"
for url in https://github.com/Some/dotfiles.git https://github.com/some/dotfiles git@github.com:some/Dotfiles.git ssh://git@github.com/some/dotfiles/; do
  eq "$url" some/dotfiles "$(repo_of "$url")"
done

# whose computer it is: the owner's CLAUDE.md is linked for the owner alone, and someone else's own is left be
whose() (
  load fedora
  DOTFILES=$T/mine
  stub gh "[[ \$1 == api && -n '$1' ]] && echo '$1'"
  if yours; then echo yes; else echo no; fi
)
mkdir -p "$T/mine"
git -C "$T/mine" init -q
for url in https://github.com/Some/dotfiles.git git@github.com:Some/dotfiles.git; do
  git -C "$T/mine" remote remove origin 2>/dev/null || true
  git -C "$T/mine" remote add origin "$url"
  eq "the owner, $url" yes "$(whose some)"
  eq "someone else" no "$(whose another)"
  eq "not signed in" no "$(whose "")"
done
mkdir -p "$HOME/.claude"
echo theirs >"$HOME/.claude/CLAUDE.md"
(load fedora; DOT_YOURS=no; link_home) >/dev/null
eq "their own stays" theirs "$(cat "$HOME/.claude/CLAUDE.md")"
no "and isn't moved aside" test -e "$HOME/.claude/CLAUDE.md.bak"
ok "the rest of claude's is linked" test -L "$HOME/.claude/statusline.sh"
(load fedora; DOT_YOURS=no; unlink_home) >/dev/null
eq "nor by uninstall" theirs "$(cat "$HOME/.claude/CLAUDE.md")"
rm "$HOME/.claude/CLAUDE.md"
(load fedora; DOT_YOURS=no; link_home) >/dev/null
no "with none of their own, none" test -e "$HOME/.claude/CLAUDE.md"
(load fedora; DOT_YOURS=yes; link_home) >/dev/null
ok "the owner's" test -L "$HOME/.claude/CLAUDE.md"
(load fedora; stub gh 'exit 1'; link_home) >/dev/null
ok "it stays, with nobody to ask" test -L "$HOME/.claude/CLAUDE.md"
