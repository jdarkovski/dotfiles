#!/usr/bin/env bash
# shellcheck disable=SC2329 # the steps' functions run through run()
# tools/check: everything that must pass before a change is done. It's this repository's own: the repo
# plugin wrote it once, from its stack, and it's edited by hand from then on. Prints PASS or FAIL for
# each step, with the end of a failing step's output, and exits 1 if any step failed.
set -u
cd "$(git rev-parse --show-toplevel)" || exit 2
failed=0
log=$(mktemp "${TMPDIR:-/tmp}/check.XXXXXX") || exit 2
trap 'rm -f "$log"' EXIT

# run <name> <command...>: one step. A pass shows only the notes it printed about skipping something;
# a failure shows the end of its output.
run() {
  local name=$1
  shift
  if "$@" >"$log" 2>&1; then
    printf 'PASS  %s\n' "$name"
    grep '^skipped:' "$log" | sed 's/^/      /'
  else
    printf 'FAIL  %s\n' "$name"
    tail -n 60 "$log" | sed 's/^/      /'
    failed=1
  fi
}

run repo tools/repo check
# {{stack checks}}

exit "$failed"
