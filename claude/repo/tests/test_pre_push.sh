# tests/test_pre_push.sh: tools/repo pre-push and .githooks/pre-push
# shellcheck shell=bash

ZERO=0000000000000000000000000000000000000000

# setup: a repository with one good commit on main and a bare origin
setup() {
  new_repo
  bare_origin
  commit 'feat: first'
}

# push_quietly <ref>: pushes with the hooks off, to give origin a state
push_quietly() { git -c core.hooksPath=/dev/null push -q origin "$1"; }

# pre_push <local ref> <local oid> <remote ref> <remote oid>: tools/repo pre-push on one line of git's
pre_push() { printf '%s %s %s %s\n' "$@" | tools/repo pre-push origin ../origin.git; }

# refuses <needle> <local ref> <local oid> <remote ref> <remote oid>: pre_push refuses, saying needle
refuses() {
  local needle=$1 out
  shift
  if out=$(pre_push "$@" 2>&1); then
    fail "expected a refusal: $*"
  fi
  assert_contains "$out" "$needle"
}

test_refuses_pushing_main_once_origin_has_it() {
  setup
  push_quietly main
  commit 'feat: second'
  refuses "pull request" refs/heads/main "$(git rev-parse HEAD)" refs/heads/main "$(git rev-parse origin/main)"
}

test_allows_the_first_push_of_main() {
  setup
  assert_ok pre_push refs/heads/main "$(git rev-parse HEAD)" refs/heads/main "$ZERO"
}

test_allows_feature_branches() {
  setup
  push_quietly main
  git switch -q -c feat/x
  commit 'feat: x'
  assert_ok pre_push refs/heads/feat/x "$(git rev-parse HEAD)" refs/heads/feat/x "$ZERO"
}

test_allows_tags() {
  setup
  push_quietly main
  git tag v1.0.0
  assert_ok pre_push refs/tags/v1.0.0 "$(git rev-parse HEAD)" refs/tags/v1.0.0 "$ZERO"
}

test_refuses_deleting_main() {
  setup
  push_quietly main
  refuses "delete" '(delete)' "$ZERO" refs/heads/main "$(git rev-parse origin/main)"
}

test_the_mainline_follows_the_conf() {
  setup
  conf 'mainline=master'
  git branch -q -m master
  push_quietly master
  commit 'feat: second'
  refuses "pull request" refs/heads/master "$(git rev-parse HEAD)" refs/heads/master "$(git rev-parse origin/master)"
  assert_ok pre_push refs/heads/master "$(git rev-parse HEAD)" refs/heads/main "$ZERO"
}

test_protects_the_integration_branch() {
  setup
  conf 'integration=dev'
  push_quietly main
  git switch -q -c dev
  push_quietly dev
  commit 'feat: on dev'
  refuses "pull request" refs/heads/dev "$(git rev-parse HEAD)" refs/heads/dev "$(git rev-parse origin/dev)"
}

test_direct_branching_allows_main() {
  setup
  conf 'branching=direct'
  push_quietly main
  commit 'feat: second'
  assert_ok pre_push refs/heads/main "$(git rev-parse HEAD)" refs/heads/main "$(git rev-parse origin/main)"
}

test_refuses_new_commits_with_bad_subjects() {
  setup
  push_quietly main
  git switch -q -c feat/x
  commit 'add a thing'
  refuses "type(scope): subject" refs/heads/feat/x "$(git rev-parse HEAD)" refs/heads/feat/x "$ZERO"
}

test_refuses_new_commits_with_session_links() {
  setup
  push_quietly main
  git switch -q -c feat/x
  commit "$(printf 'feat: x\n\nClaude-Session: https://claude.ai/code/session_1')"
  refuses "session link" refs/heads/feat/x "$(git rev-parse HEAD)" refs/heads/feat/x "$ZERO"
}

test_refuses_new_commits_with_a_personal_email() {
  setup
  push_quietly main
  git config repo.requireNoreply true
  git switch -q -c feat/x
  commit 'feat: x'
  refuses "no-reply" refs/heads/feat/x "$(git rev-parse HEAD)" refs/heads/feat/x "$ZERO"
}

test_allows_new_commits_with_a_no_reply_email() {
  setup
  push_quietly main
  git config repo.requireNoreply true
  git config user.email 1+someone@users.noreply.github.com
  git switch -q -c feat/x
  commit 'feat: x'
  assert_ok pre_push refs/heads/feat/x "$(git rev-parse HEAD)" refs/heads/feat/x "$ZERO"
}

test_checks_only_commits_origin_lacks() {
  new_repo
  bare_origin
  commit 'an old subject from before the rules'
  push_quietly main
  git switch -q -c feat/x
  commit 'feat: x'
  push_quietly feat/x
  commit 'fix: y'
  assert_ok pre_push refs/heads/feat/x "$(git rev-parse HEAD)" refs/heads/feat/x "$(git rev-parse origin/feat/x)"
  assert_ok pre_push refs/heads/feat/x "$(git rev-parse HEAD)" refs/heads/feat/y "$ZERO"
}

test_the_hook_refuses_a_real_push_to_main() {
  setup
  assert_ok git push -q origin main
  commit 'feat: second'
  assert_fails git push -q origin main
}

test_the_hook_runs_tools_check() {
  setup
  push_quietly main
  git switch -q -c feat/x
  commit 'feat: x'
  printf '#!/bin/sh\nexit 1\n' >tools/check
  chmod +x tools/check
  assert_fails git push -q origin feat/x
  printf '#!/bin/sh\nexit 0\n' >tools/check
  assert_ok git push -q origin feat/x
}

# fake_lfs: a git-lfs on PATH that logs its arguments and the lines it's given
fake_lfs() {
  mkdir -p ../bin
  printf '#!/usr/bin/env bash\n{ echo "args: $*"; cat; } >>"%s/../lfs.log"\n' "$PWD" >../bin/git-lfs
  chmod +x ../bin/git-lfs
  PATH=$(cd ../bin && pwd):$PATH
}

test_the_hook_hands_the_push_to_git_lfs() {
  setup
  printf '*.bin filter=lfs diff=lfs merge=lfs -text\n' >.gitattributes
  commit 'build: lfs for binaries'
  push_quietly main
  fake_lfs
  git switch -q -c feat/x
  commit 'feat: x'
  assert_ok git push -q origin feat/x
  assert_contains "$(cat ../lfs.log)" "args: pre-push origin"
  assert_contains "$(cat ../lfs.log)" "refs/heads/feat/x $(git rev-parse HEAD) refs/heads/feat/x"
}

test_the_hook_leaves_lfs_alone_without_it() {
  setup
  fake_lfs
  assert_ok git push -q origin main
  assert_ok test ! -e ../lfs.log
}

test_the_hook_needs_git_lfs_for_an_lfs_repository() {
  setup
  printf '*.bin filter=lfs diff=lfs merge=lfs -text\n' >.gitattributes
  commit 'build: lfs for binaries'
  mkdir ../nolfs
  local t
  for t in bash env git sed awk grep tr tail head cat mktemp rm sort cut dirname basename printf; do
    if command -v "$t" >/dev/null 2>&1 && [[ $(command -v "$t") == /* ]]; then ln -s "$(command -v "$t")" "../nolfs/$t"; fi
  done
  local out
  out=$(PATH=$(cd ../nolfs && pwd) git push origin main 2>&1) && fail "expected the push to be refused"
  assert_contains "$out" "git-lfs isn't installed"
}

test_the_hook_runs_the_repositorys_own_pre_push_local() {
  setup
  # shellcheck disable=SC2016 # the $(...) is the hook's, run when it runs
  printf '#!/usr/bin/env bash\ncat >"$(git rev-parse --show-toplevel)/local-saw"\n' >.githooks/pre-push.local
  chmod +x .githooks/pre-push.local
  git switch -q -c feat/x
  commit 'feat: x'
  assert_ok git push -q origin feat/x
  assert_contains "$(cat local-saw)" "refs/heads/feat/x"
}

test_refuses_a_session_link_on_a_comment_line_of_a_new_commit() {
  setup
  push_quietly main
  git switch -q -c feat/x
  commit "$(printf 'feat: x\n\n# Claude-Session: https://claude.ai/code/session_1')"
  refuses "session link" refs/heads/feat/x "$(git rev-parse HEAD)" refs/heads/feat/x "$ZERO"
}
