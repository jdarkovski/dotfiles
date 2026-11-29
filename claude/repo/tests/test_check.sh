# tests/test_check.sh: tools/repo check
# shellcheck shell=bash

# setup_check [mainline]: a repository on mainline (default main), pushed to a bare origin and tagged
# v0.1.0, with version files at 0.1.0, a changelog whose newest release is 0.1.0, and
# changelog_paths=src/ Cargo.toml; then a feature branch, feat/x
setup_check() {
  local mainline=${1:-main}
  new_repo
  bare_origin
  conf "mainline=$mainline" 'version_files=Cargo.toml VERSION' 'changelog_paths=src/ Cargo.toml'
  printf '[package]\nname = "tool"\nversion = "0.1.0"\n' >Cargo.toml
  printf '0.1.0\n' >VERSION
  printf '# Changelog\n\n## [Unreleased]\n\n## [0.1.0] - 2026-01-01\n\n- First.\n' >CHANGELOG.md
  commit 'feat: first' src/main.rs
  if [[ $mainline != main ]]; then git branch -q -m "$mainline"; fi
  git tag v0.1.0
  git -c core.hooksPath=/dev/null push -q origin "$mainline" v0.1.0
  git switch -q -c feat/x
}

# unreleased <text>: adds an entry under ## [Unreleased]
unreleased() {
  awk -v t="$1" '{ print } /^## \[Unreleased\]/ { print ""; print "- " t }' CHANGELOG.md >CHANGELOG.tmp
  mv CHANGELOG.tmp CHANGELOG.md
}

# check_fails <needle>...: tools/repo check fails, saying every needle
check_fails() {
  local out needle
  if out=$(tools/repo check 2>&1); then fail "expected check to fail"; fi
  for needle in "$@"; do assert_contains "$out" "$needle"; done
}

test_a_clean_branch_passes() {
  setup_check
  local out
  out=$(tools/repo check 2>&1) || fail "check failed: $out"
  assert_eq "" "$out"
}

test_a_code_change_needs_a_changelog_entry() {
  setup_check
  commit 'feat: more' src/main.rs
  check_fails "changelog:" "src/main.rs" "## [Unreleased]"
  unreleased 'More.'
  commit 'docs: the entry'
  assert_ok tools/repo check
}

test_a_docs_change_needs_no_entry() {
  setup_check
  commit 'docs: words' docs/guide.md
  assert_ok tools/repo check
}

test_changelog_paths_without_a_slash_are_exact() {
  setup_check
  commit 'build: a nested manifest' crates/Cargo.toml
  assert_ok tools/repo check
  printf '[package]\nname = "tool"\nversion = "0.1.0"\nedition = "2021"\n' >Cargo.toml
  commit 'build: an edition'
  check_fails "changelog:" "Cargo.toml"
}

test_an_entry_from_the_mainline_doesnt_count() {
  setup_check
  git switch -q main
  unreleased 'From main.'
  commit 'docs: an entry on main'
  git -c core.hooksPath=/dev/null push -q origin main
  git switch -q feat/x
  commit 'feat: more' src/main.rs
  check_fails "changelog:"
}

test_generated_changelogs_skip_the_entry_rule() {
  setup_check
  conf 'version_files=Cargo.toml VERSION' 'changelog_paths=src/' 'changelog=generated'
  commit 'feat: more' src/main.rs
  assert_ok tools/repo check
}

test_the_mainline_needs_no_entry() {
  setup_check
  git switch -q main
  commit 'feat: straight to main' src/main.rs
  assert_ok tools/repo check
}

test_version_files_must_agree() {
  setup_check
  printf '0.2.0\n' >VERSION
  commit 'chore: a stray version'
  check_fails "versions:" "Cargo.toml 0.1.0" "VERSION 0.2.0"
}

test_version_files_must_be_readable() {
  setup_check
  printf '[package]\nname = "tool"\n' >Cargo.toml
  commit 'chore: no version'
  check_fails "versions:" "no version in Cargo.toml"
}

test_versions_must_match_the_newest_release() {
  setup_check
  printf '0.2.0\n' >VERSION
  printf '[package]\nname = "tool"\nversion = "0.2.0"\n' >Cargo.toml
  commit 'chore: versions ahead of the changelog'
  check_fails "versions:" "0.2.0" "newest release is 0.1.0"
}

test_tags_mustnt_pass_the_newest_release() {
  setup_check
  git tag v0.2.0
  check_fails "versions:" "v0.2.0"
}

test_branch_commits_follow_the_rules() {
  setup_check
  unreleased 'More.'
  commit 'add a thing' src/main.rs
  check_fails "commits:" "type(scope): subject"
}

test_only_the_branch_commits_are_checked() {
  new_repo
  bare_origin
  commit 'an old subject from before the rules'
  git -c core.hooksPath=/dev/null push -q origin main
  git switch -q -c feat/x
  commit 'docs: words' docs/guide.md
  assert_ok tools/repo check
}

test_the_mainline_follows_the_conf() {
  setup_check master
  commit 'feat: more' src/main.rs
  check_fails "changelog:"
  unreleased 'More.'
  commit 'docs: the entry'
  assert_ok tools/repo check
}

test_a_shallow_clone_skips_what_needs_a_base() {
  setup_check
  unreleased 'More.'
  commit 'feat: more' src/main.rs
  git -c core.hooksPath=/dev/null push -q origin feat/x
  cd .. || return 1
  git clone -q --depth 1 --branch feat/x "file://$PWD/origin.git" shallow
  cd shallow || return 1
  local out
  out=$(tools/repo check 2>&1) || fail "check failed: $out"
  assert_contains "$out" "skipped: changelog (no base to compare with)"
  assert_contains "$out" "skipped: commits (no base to compare with)"
}

test_a_detached_head_in_ci() {
  setup_check
  commit 'add a thing' src/main.rs
  git checkout -q --detach
  local out
  if out=$(GITHUB_BASE_REF=main GITHUB_HEAD_REF=feat/x tools/repo check 2>&1); then fail "expected check to fail"; fi
  assert_contains "$out" "commits:"
  assert_contains "$out" "changelog:"
  assert_not_contains "$out" "skipped"
}

test_a_push_to_the_mainline_in_ci() {
  setup_check
  git switch -q main
  commit 'feat: straight to main' src/main.rs
  git checkout -q --detach
  assert_ok env GITHUB_REF_NAME=main tools/repo check
}

test_lint_commits() {
  new_repo
  commit 'feat: good'
  commit 'bad subject'
  commit "$(printf 'fix: y\n\nClaude-Session: https://claude.ai/code/session_1')"
  local out status=0
  out=$(tools/repo lint-commits HEAD) || status=$?
  assert_eq 1 "$status"
  assert_eq 2 "$(printf '%s\n' "$out" | cut -d: -f1 | sort -u | grep -c .)"
  assert_contains "$out" "$(git rev-parse --short HEAD~1): the subject [bad subject]"
  assert_ok tools/repo lint-commits HEAD~2
}

test_lint_commits_fails_when_git_cant_read_the_revisions() {
  new_repo
  commit 'feat: good'
  local err status=0
  err=$(tools/repo lint-commits HEAD~5..HEAD 2>&1 >/dev/null) || status=$?
  assert_eq 2 "$status"
  assert_contains "$err" "lint-commits: git can't list the commits in HEAD~5..HEAD"
}

test_a_pull_request_from_a_forks_main_needs_its_changelog_entry() {
  setup_check
  commit 'feat: more' src/main.rs
  git checkout -q --detach
  local out
  if out=$(GITHUB_BASE_REF=main GITHUB_HEAD_REF=main tools/repo check 2>&1); then fail "expected check to fail"; fi
  assert_contains "$out" "changelog:"
}

test_a_local_detached_head_says_it_skipped_the_changelog_rule() {
  setup_check
  commit 'feat: more' src/main.rs
  git checkout -q --detach
  local out
  out=$(env -u GITHUB_BASE_REF -u GITHUB_HEAD_REF -u GITHUB_REF_NAME tools/repo check 2>&1) || fail "check failed: $out"
  assert_contains "$out" "skipped: changelog"
}

test_lint_commits_reads_a_stored_message_whole() {
  new_repo
  commit "$(printf 'feat: x\n\n# Claude-Session: https://claude.ai/code/session_1')"
  commit "$(printf 'fix: y\n\nbody\n# ------------------------ >8 ------------------------\nClaude-Session: https://claude.ai/code/session_2')"
  local out status=0
  out=$(tools/repo lint-commits HEAD) || status=$?
  assert_eq 1 "$status"
  assert_eq 2 "$(printf '%s\n' "$out" | grep -c 'session link')"
}

test_a_file_with_a_non_ascii_name_needs_its_changelog_entry() {
  setup_check
  commit 'feat: music' 'src/música.rs'
  check_fails "changelog:" "src/música.rs"
}
