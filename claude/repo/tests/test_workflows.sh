# tests/test_workflows.sh: the scripts in the kit's rules.yml, run as GitHub runs them
# shellcheck shell=bash
# shellcheck disable=SC2016 # literal $ in single quotes is on purpose here

RULES=$KIT/workflows/rules.yml
TITLE_STEP="The title is a conventional subject"
LINK_STEP="No session links"
ZERO=0000000000000000000000000000000000000000

# step <workflow> <name>: the run: block of the step with that name, unindented
step() {
  awk -v want="- name: $2" '
    !found && index($0, want) && substr($0, index($0, want)) == want { found = 1; next }
    found && !inrun && /^ *run: \|$/ { match($0, /^ */); indent = RLENGTH + 2; inrun = 1; next }
    inrun {
      if ($0 != "" && match($0, /^ */) && RLENGTH < indent) exit
      print substr($0, indent + 1)
    }
  ' "$1"
}

# run_step <name> [VAR=value...]: runs the rules.yml step with that name, here, as GitHub's bash does
run_step() {
  local script
  script=$(step "$RULES" "$1")
  [[ -n $script ]] || fail "rules.yml has no step named $1"
  shift
  env "$@" bash --noprofile --norc -eo pipefail -c "$script"
}

# setup: a repository with the kit, a commit on main, and a branch with two more
setup() {
  new_repo
  conf 'branching=feature'
  commit 'chore: start'
  BASE=$(git rev-parse HEAD)
  git switch -q -c feat/x
  commit 'feat: one'
  commit 'fix: two'
  HEAD_OF_BRANCH=$(git rev-parse HEAD)
}

# with_link <subject>: a commit whose message holds a session trailer
with_link() {
  git -c core.hooksPath=/dev/null commit -q --allow-empty -m "$1" -m "Claude-Session: https://claude.ai/code/session_01Abc"
}

test_the_steps_are_there() {
  assert_contains "$(step "$RULES" "$TITLE_STEP")" 'tools/repo subject-ok'
  assert_contains "$(step "$RULES" "$LINK_STEP")" 'exit "$found"'
  assert_contains "$(cat "$RULES")" 'fetch-depth: 0'
  assert_contains "$(cat "$RULES")" '  rules:'
}

test_a_conventional_title_passes() {
  setup
  assert_ok run_step "$TITLE_STEP" "TITLE=feat(net): add a thing" NUMBER=12
}

test_a_title_that_isnt_conventional_fails() {
  setup
  local out
  out=$(run_step "$TITLE_STEP" "TITLE=Add a thing" NUMBER=12 2>&1) && fail "expected the title to fail"
  assert_contains "$out" "::error title=The pull request's title::"
  assert_contains "$out" "[Add a thing (#12)]"
}

test_the_title_has_room_for_its_number() {
  setup
  local fits too_long
  fits="feat: $(printf 'a%.0s' $(seq 1 88))"
  too_long="${fits}b"
  assert_eq 94 "${#fits}"
  assert_ok run_step "$TITLE_STEP" "TITLE=$fits" NUMBER=12
  assert_fails run_step "$TITLE_STEP" "TITLE=$too_long" NUMBER=12
}

test_clean_commits_and_body_pass() {
  setup
  assert_ok run_step "$LINK_STEP" GITHUB_EVENT_NAME=pull_request "BODY=## What
A thing.

Co-Authored-By: Claude <noreply@anthropic.com>" "BASE_SHA=$BASE" "HEAD_SHA=$HEAD_OF_BRANCH"
}

test_a_session_link_in_the_body_fails() {
  setup
  local out
  out=$(run_step "$LINK_STEP" GITHUB_EVENT_NAME=pull_request "BODY=Made in https://claude.ai/code/session_01Abc" \
    "BASE_SHA=$BASE" "HEAD_SHA=$HEAD_OF_BRANCH" 2>&1) && fail "expected the body to fail"
  assert_contains "$out" "The pull request's body holds a Claude session link"
}

test_a_session_link_in_a_commit_fails() {
  setup
  with_link 'feat: three'
  local sha out
  sha=$(git rev-parse --short=7 HEAD)
  commit 'fix: four'
  out=$(run_step "$LINK_STEP" GITHUB_EVENT_NAME=pull_request BODY= "BASE_SHA=$BASE" "HEAD_SHA=$(git rev-parse HEAD)" 2>&1) &&
    fail "expected the commit to fail"
  assert_contains "$out" "Commit $sha holds a Claude session link"
}

test_history_before_the_base_isnt_checked() {
  new_repo
  conf 'branching=feature'
  with_link 'chore: an old commit'
  local base
  base=$(git rev-parse HEAD)
  git switch -q -c feat/x
  commit 'feat: one'
  assert_ok run_step "$LINK_STEP" GITHUB_EVENT_NAME=pull_request BODY= "BASE_SHA=$base" "HEAD_SHA=$(git rev-parse HEAD)"
}

test_a_push_with_no_earlier_commit_checks_its_head() {
  new_repo
  conf 'branching=feature'
  with_link 'chore: an old commit'
  commit 'feat: one'
  assert_ok run_step "$LINK_STEP" GITHUB_EVENT_NAME=push BODY= "BASE_SHA=$ZERO" "HEAD_SHA=$(git rev-parse HEAD)"
  with_link 'feat: two'
  assert_fails run_step "$LINK_STEP" GITHUB_EVENT_NAME=push BODY= "BASE_SHA=$ZERO" "HEAD_SHA=$(git rev-parse HEAD)"
}

test_a_push_whose_earlier_commit_is_gone_checks_its_head() {
  setup
  assert_ok run_step "$LINK_STEP" GITHUB_EVENT_NAME=push BODY= "BASE_SHA=1234567890123456789012345678901234567890" \
    "HEAD_SHA=$HEAD_OF_BRANCH"
}

test_a_push_checks_every_commit_it_brings() {
  setup
  with_link 'feat: three'
  commit 'fix: four'
  assert_fails run_step "$LINK_STEP" GITHUB_EVENT_NAME=push BODY= "BASE_SHA=$BASE" "HEAD_SHA=$(git rev-parse HEAD)"
}
