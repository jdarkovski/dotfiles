# tests/test_rattle.sh: rattle: its proof checker built once for each commit, its compiler only by rattle-build,
# and gone with the module unless there's something of yours in it
# shellcheck shell=bash
# shellcheck disable=SC2016 # a stub's body is expanded when the stub runs
# shellcheck disable=SC2030,SC2031 # each case runs in a subshell of its own, on purpose
# shellcheck source=helpers.sh
source "$(dirname "$0")/helpers.sh"
unset CARGO_HOME RUSTUP_HOME
repo=$HOME/.local/share/claude-skills/rattle
commit() { git -C "$repo" -c user.name=t -c user.email=t@example.invalid commit -q --allow-empty -m "$1"; }
mkdir -p "$repo"/{antt,rattle,skills/rattle} "$HOME/.cargo/bin" "$HOME/.local/bin" "$HOME/.claude/skills"
git -C "$repo" init -q
printf 'target/\n/rattle/build\n' >"$repo/.gitignore"
printf '#!/bin/bash\necho bootstrap >>"$T/calls"\n[[ -z ${FAIL:-} ]] || exit 1\nmkdir -p "$(dirname "$0")/build"\necho rattle >"$(dirname "$0")/build/rattle"\nchmod +x "$(dirname "$0")/build/rattle"\n' >"$repo/rattle/bootstrap.sh"
chmod +x "$repo/rattle/bootstrap.sh"
git -C "$repo" add -A
commit one
stub cargo '[[ -z ${FAIL:-} ]] || exit 1; mkdir -p "$CARGO_TARGET_DIR/release"; touch "$CARGO_TARGET_DIR/release/antt"; chmod +x "$CARGO_TARGET_DIR/release/antt"'
mv "$T/bin/cargo" "$HOME/.cargo/bin/cargo"
echo 'flags : fpu avx2 bmi' >"$T/cpu"
export CPUINFO=$T/cpu
stub uname '[[ $1 == -m ]] && echo x86_64 || echo Linux'

install_it() ( load fedora; rattle_install 2>&1; printf 'todo: %s\n' "${TODOS[@]}" )
update_it() ( load fedora; rattle_update; printf 'todo: %s\n' "${TODOS[@]}" )
out=$(FAIL=1 install_it)
[[ $out == *"AnTT, Rattle's proof checker, didn't build"* ]] || fail "a build that fails is said: $out"
no "and there's no antt" test -e "$HOME/.local/bin/antt"
out=$(install_it)
called "cargo build --release -p antt -p antt-core"
[[ $out == *"run rattle-build"* ]] || fail "the compiler is left to you: $out"
not_called bootstrap
ok "antt is on the path" test -x "$HOME/.local/bin/antt"
install_it >/dev/null
not_called cargo
eq "an update has nothing to say" "todo: " "$(update_it)"
commit two
[[ $(update_it) == *"newer Rattle"* ]] || fail "a new commit is said"
not_called cargo
install_it >/dev/null
called "cargo build"
echo 'flags : fpu' >"$T/cpu"
out=$(install_it)
[[ $out == *AVX2* ]] || fail "an older processor is told: $out"

# the compiler, when asked for
build=$REPO/fedora/home/rattle/.local/bin/rattle-build
stub rustup
stub df 'printf "Avail\n%sG\n" "${FREE:-500}"'
stub systemd-inhibit 'while [[ $1 == --* ]]; do shift; done; exec "$@"'
export MEMINFO=$T/memory
echo 'MemTotal: 16000000 kB' >"$MEMINFO"
out=$("$build" 2>&1) && fail "too little memory"
[[ $out == *"this computer has 15 GB"* ]] || fail "memory is said: $out"
echo 'MemTotal: 65000000 kB' >"$MEMINFO"
out=$(FREE=5 "$build" 2>&1) && fail "too little disk"
not_called bootstrap
out=$(FAIL=1 "$build" 2>&1) && fail "a build that stops fails"
[[ $out == *"the build stopped"* ]] || fail "and says so: $out"
no "no rattle yet" test -e "$HOME/.local/bin/rattle"
: >"$T/calls"
"$build" >/dev/null
called "rustup target add x86_64-unknown-linux-musl"
called bootstrap
ok "rattle is on the path" test -x "$HOME/.local/bin/rattle"
: >"$T/calls"
"$build" >/dev/null
not_called bootstrap

# off with the module
ln -s "$repo/skills/rattle" "$HOME/.claude/skills/rattle"
echo mine >"$repo/mine.rt"
(load fedora; no "with a file of yours it stays" eval 'rattle_remove 2>/dev/null')
ok "all of it" test -e "$repo/mine.rt"
rm "$repo/mine.rt"
echo mine >"$HOME/.local/bin/antt-core.mine"
(load fedora; rattle_remove)
no "gone" test -e "$repo"
for link in .local/bin/antt .local/bin/rattle .claude/skills/rattle; do no "$link too" test -L "$HOME/$link"; done
ok "nothing else" test -e "$HOME/.local/bin/antt-core.mine"
