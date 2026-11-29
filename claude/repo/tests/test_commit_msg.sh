# tests/test_commit_msg.sh: tools/repo commit-msg, subject-ok and conf
# shellcheck shell=bash

# msg <text>: tools/repo commit-msg on a message, with printf's escapes (\n, \r) in text
msg() {
  printf '%b' "$1" >msg.txt
  tools/repo commit-msg msg.txt
}

test_accepts_conventional_subjects() {
  new_repo
  local s
  for s in 'feat: add a thing' 'fix(net): stop a desync' 'feat(ui)!: new layout' 'chore(release): 1.2.0' \
    'feat: health and a sword (#15)' 'revert: undo the thing'; do
    assert_ok msg "$s\n"
  done
}

test_accepts_subjects_git_writes() {
  new_repo
  local s
  for s in "Merge branch 'x'" 'Revert "feat: x"' 'fixup! feat: x' 'squash! feat: x' 'amend! feat: x'; do
    assert_ok msg "$s\n"
  done
}

test_ignores_comment_lines() {
  new_repo
  assert_ok msg '# Please enter the commit message\nfeat: x\n# wip: not a subject\n'
}

test_ignores_what_follows_the_scissors() {
  new_repo
  assert_ok msg 'feat: x\n\nbody\n# ------------------------ >8 ------------------------\nClaude-Session: https://claude.ai/code/session_1\nnot blank\n'
}

test_accepts_crlf_messages() {
  new_repo
  assert_ok msg 'feat: x\r\n\r\nbody\r\n'
}

test_refuses_subjects_that_arent_conventional() {
  new_repo
  local s
  for s in 'Feature: x' 'feat:x' 'feat (ui): x' 'wip: x' 'feat: ' 'add a thing' ''; do
    assert_fails msg "$s\n"
  done
}

test_scopes_follow_the_conf() {
  new_repo
  conf 'scopes=net ui'
  assert_fails msg 'feat(audio): x\n'
  assert_ok msg 'feat(net): x\n'
  assert_ok msg 'feat: x\n'
}

test_types_follow_the_conf() {
  new_repo
  conf 'types=feat fix'
  assert_fails msg 'docs: x\n'
  assert_ok msg 'fix: x\n'
}

test_refuses_subjects_over_100_characters() {
  new_repo
  local long95 long94
  long95=$(printf 'a%.0s' {1..95})
  long94=$(printf 'a%.0s' {1..94})
  assert_fails msg "feat: $long95\n"
  assert_ok msg "feat: $long94\n"
}

test_refuses_text_on_the_second_line() {
  new_repo
  assert_fails msg 'feat: x\nbody on line two\n'
}

test_refuses_a_session_trailer() {
  new_repo
  assert_fails msg 'feat: x\n\nbody\n\nClaude-Session: https://claude.ai/code/session_01Abc\n'
}

test_refuses_a_session_url_in_the_body() {
  new_repo
  assert_fails msg 'feat: x\n\nsee https://claude.ai/code/session_01Abc\n'
}

test_refuses_a_session_trailer_in_any_case() {
  new_repo
  assert_fails msg 'feat: x\n\nclaude-session: x\n'
}

test_allows_co_authored_by() {
  new_repo
  assert_ok msg 'feat: x\n\nbody\n\nCo-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>\n'
}

test_says_what_is_wrong() {
  new_repo
  local out
  out=$(msg 'add a thing\n' 2>&1) || true
  assert_contains "$out" "type(scope): subject"
  out=$(msg 'feat: x\n\nClaude-Session: https://claude.ai/code/session_1\n' 2>&1) || true
  assert_contains "$out" "session link"
}

test_refuses_a_personal_email_when_no_reply_is_required() {
  new_repo
  git config repo.requireNoreply true
  assert_fails msg 'feat: x\n'
  git config user.email 1+someone@users.noreply.github.com
  assert_ok msg 'feat: x\n'
}

test_ignores_the_email_when_no_reply_isnt_required() {
  new_repo
  assert_ok msg 'feat: x\n'
}

test_conf_has_defaults() {
  new_repo
  assert_eq main "$(tools/repo conf mainline)"
  assert_eq feature "$(tools/repo conf branching)"
  assert_eq claude "$(tools/repo conf merge)"
  assert_eq manual "$(tools/repo conf changelog)"
  assert_eq kit "$(tools/repo conf release)"
  assert_eq "" "$(tools/repo conf scopes)"
  assert_eq "feat fix perf refactor test docs build ci chore revert" "$(tools/repo conf types)"
}

test_conf_reads_values_without_comments() {
  new_repo
  conf 'mainline=master  # the old name' 'scopes= net  ui ' 'types='
  assert_eq master "$(tools/repo conf mainline)"
  assert_eq "net  ui" "$(tools/repo conf scopes)"
  assert_eq "feat fix perf refactor test docs build ci chore revert" "$(tools/repo conf types)"
}

test_subject_ok() {
  new_repo
  assert_ok tools/repo subject-ok 'feat: add a thing'
  assert_fails tools/repo subject-ok 'add a thing'
}

test_the_hook_runs_on_commit() {
  new_repo
  echo a >a
  git add a
  assert_fails git commit -q -m 'add a'
  assert_ok git commit -q -m 'feat: add a'
}

test_the_kits_own_subjects_pass_whatever_types_and_scopes_the_conf_lists() {
  new_repo
  conf 'types=feat fix' 'scopes=cli'
  assert_ok tools/repo subject-ok 'chore(release): 0.1.0'
  assert_ok tools/repo subject-ok 'chore(repo): adopt the repo kit'
  assert_ok tools/repo subject-ok 'ci(deps): bump actions/checkout from 6 to 7'
  assert_ok tools/repo subject-ok 'build(deps): bump serde from 1.0.1 to 1.0.2'
  assert_ok tools/repo subject-ok 'build(deps-dev): bump vitest from 3 to 4 (#12)'
  assert_fails tools/repo subject-ok 'chore(other): x'
  assert_fails tools/repo subject-ok 'chore: x'
}

test_refuses_a_session_link_on_a_comment_line() {
  new_repo
  # git keeps comment lines in a message given with -m or -F, so this one would be stored
  assert_fails_with "session link" msg 'feat: x\n\n# Claude-Session: https://claude.ai/code/session_1\n'
}

test_a_title_cant_take_one_of_gits_own_forms() {
  new_repo
  local t
  for t in 'Merge the new parser' 'Revert "feat: x (#3)"' 'fixup! feat: x' 'squash! feat: x' 'amend! feat: x'; do
    assert_fails_with "git's own" tools/repo subject-ok "$t"
  done
  assert_fails_with "revert:" tools/repo subject-ok 'Revert "feat: x"'
  assert_ok msg 'Revert "feat: x"\n'
}
