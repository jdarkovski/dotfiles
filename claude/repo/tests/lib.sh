# tests/lib.sh: helpers for the repo plugin's tests, which tests/run sources before each test file
# shellcheck shell=bash

PLUGIN=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
KIT=$PLUGIN/kit

fail() {
  printf '    %s\n' "$*" >&2
  return 1
}

# assert_ok <cmd...>: the command succeeds
assert_ok() { "$@" >/dev/null 2>&1 || fail "expected success: $*"; }

# assert_fails <cmd...>: the command fails
assert_fails() {
  if "$@" >/dev/null 2>&1; then fail "expected failure: $*"; fi
}

# assert_fails_with <needle> <cmd...>: the command fails, and its output says needle
assert_fails_with() {
  local needle=$1 out
  shift
  if out=$("$@" 2>&1); then fail "expected failure: $*"; fi
  assert_contains "$out" "$needle"
}

# assert_eq <want> <got>
assert_eq() { [[ $1 == "$2" ]] || fail "expected [$1], got [$2]"; }

# assert_contains <haystack> <needle>
assert_contains() { [[ $1 == *"$2"* ]] || fail "expected [$2] in [$1]"; }

# assert_not_contains <haystack> <needle>
assert_not_contains() { [[ $1 != *"$2"* ]] || fail "didn't expect [$2] in [$1]"; }

# new_repo [dir]: a git repository on main in dir (default ./repo), with the kit's tools/repo and git
# hooks in place, made the current folder
new_repo() {
  local dir=${1:-repo}
  mkdir -p "$dir"
  cd "$dir" || return 1
  git init -q -b main
  git config user.name Tester
  git config user.email tester@example.com
  git config commit.gpgsign false
  git config tag.gpgsign false
  mkdir -p tools .githooks .github
  cp "$KIT/tools/repo" tools/repo
  cp "$KIT/githooks/"* .githooks/
  git config core.hooksPath .githooks
}

# conf <line>...: writes .github/repo.conf
conf() { printf '%s\n' "$@" >.github/repo.conf; }

# commit <subject> [file] [content]: changes file (default ./file) and commits it with the hooks off, so
# tests can make any history they need
commit() {
  local file=${2:-file}
  mkdir -p "$(dirname "$file")"
  printf '%s\n' "${3:-$RANDOM$RANDOM}" >>"$file"
  git add -A
  git -c core.hooksPath=/dev/null commit -q -m "$1"
}

# bare_origin: a bare repository as origin, in ../origin.git
bare_origin() {
  git init -q --bare ../origin.git
  git remote add origin ../origin.git
}
