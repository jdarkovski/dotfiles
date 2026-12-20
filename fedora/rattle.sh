# fedora/rattle.sh: rattle, anthropic's verified language, and antt, the proof checker its contracts are written
# in. it has no releases and only runs on x86-64 linux, so both are built from its repo, the copy claude's rattle
# and antt skills come from (shared/claude-skills.txt, which also says which commit). antt is built here, and the
# compiler, which takes hours, when you run rattle-build
# shellcheck shell=bash

RATTLE=${XDG_DATA_HOME:-$HOME/.local/share}/claude-skills/rattle

rattle_install() {
  if [[ ! -d $RATTLE/.git ]]; then
    todo "Rattle didn't download: run dot install again"
    return 0
  fi
  installed_note tool rattle
  if [[ $(uname -m) != x86_64 ]] || ! grep -qsw avx2 "${CPUINFO:-/proc/cpuinfo}"; then
    warn "Rattle needs an x86-64 processor with AVX2, so only its skills are here"
    return 0
  fi
  rattle_antt || todo "AnTT, Rattle's proof checker, didn't build: run dot install again"
  if [[ ! -x $RATTLE/rattle/build/rattle ]]; then
    todo "build Rattle's compiler when the computer can be left alone for some hours: run rattle-build"
  fi
}

# rattle_update: a new commit is there to build, but never built unasked
rattle_update() {
  local commit
  commit=$(git -C "$RATTLE" rev-parse HEAD 2>/dev/null) || return 0
  if [[ -e $RATTLE/antt/target/built && $(<"$RATTLE/antt/target/built") != "$commit" ]]; then
    todo "there's a newer Rattle here: run dot install to build its proof checker, and rattle-build for the compiler"
  fi
}

# rattle_antt: antt at the repo's commit, with the rust it pins, which rustup gets by itself
rattle_antt() {
  local commit target=$RATTLE/antt/target bin
  commit=$(git -C "$RATTLE" rev-parse HEAD) || return 1
  if [[ ! -x $target/release/antt || $(cat "$target/built" 2>/dev/null) != "$commit" ]]; then
    say "building antt, rattle's proof checker, which can take 15 minutes"
    # in its folder, as that's where it says which rust
    (cd "$RATTLE/antt" && CARGO_TARGET_DIR=$target "${CARGO_HOME:-$HOME/.cargo}/bin/cargo" build --release -p antt -p antt-core </dev/null) || return 1
    echo "$commit" >"$target/built"
  fi
  mkdir -p "$HOME/.local/bin"
  for bin in antt antt-core; do ln -sfn "$target/release/$bin" "$HOME/.local/bin/$bin"; done
}

# rattle_remove: the copy of its repo with what was built in it, unless you've put something of your own there
rattle_remove() {
  local changes link
  changes=$(git -C "$RATTLE" status --porcelain 2>/dev/null) || return 1
  if [[ -n $changes ]]; then
    warn "there are files of yours in $RATTLE, so it stays"
    return 1
  fi
  for link in "$HOME/.local/bin"/{antt,antt-core,rattle} "$HOME/.claude/skills"/{antt,rattle}; do
    if [[ -L $link && $(readlink "$link") == "$RATTLE"/* ]]; then rm -f "$link"; fi
  done
  rm -rf "${RATTLE:?}"
}
