# tests/test_guard.sh: hooks/git-guard, Claude's PreToolUse guard on Bash
# shellcheck shell=bash
# shellcheck disable=SC2016 # literal $ in single quotes is on purpose here

GUARD=$PLUGIN/hooks/git-guard
LINK='Claude-Session: https://claude.ai/code/session_01Abc'

# guard <command>: the guard's verdict on a command run here
guard() {
  jq -n --arg c "$1" --arg d "$PWD" '{tool_name: "Bash", tool_input: {command: $c}, cwd: $d}' | "$GUARD"
}

# blocks <needle> <command>: the guard blocks the command (exit 2), saying needle
blocks() {
  local out status=0
  out=$(guard "$2" 2>&1) || status=$?
  assert_eq 2 "$status" || fail "for: $2"
  assert_contains "$out" "$1"
}

# allows <command>: the guard lets the command run
allows() { guard "$1" >/dev/null 2>&1 || fail "expected the guard to allow: $1"; }

# kit_repo [conf line...]: a repository with the kit and a repo.conf, and a bare origin, in a clone set
# up for its rules (the hooks on, and the no-reply check decided)
kit_repo() {
  new_repo
  bare_origin
  conf "${@:-branching=feature}"
  git config repo.requireNoreply false
}

test_allows_ordinary_commands() {
  allows 'ls -la'
  allows 'git status'
  allows "git log --grep='claude.ai/code/session' --oneline"
  allows 'echo https://claude.ai/code/session_1'
}

test_blocks_a_session_link_in_a_commit_anywhere() {
  blocks "session link" "git commit -m \"feat: x

$LINK\""
}

test_blocks_a_session_link_in_a_heredoc_commit() {
  blocks "session link" "git commit -m \"\$(cat <<'EOF'
feat: x

Co-Authored-By: Claude <noreply@anthropic.com>
$LINK
EOF
)\""
  blocks "session link" "git commit -F - <<'EOF'
feat: x

$LINK
EOF"
}

test_blocks_a_session_link_in_a_message_file() {
  printf 'feat: x\n\n%s\n' "$LINK" >msg.txt
  blocks "session link" 'git commit -F msg.txt'
  printf 'feat: x\n' >ok.txt
  allows 'git commit -F ok.txt'
}

test_blocks_a_session_link_in_a_pull_request() {
  blocks "session link" 'gh pr create --title "feat: x" --body "Made with https://claude.ai/code/session_01Abc"'
  blocks "session link" 'gh pr edit 3 --body "https://claude.ai/code/session_01Abc"'
  blocks "session link" 'gh pr merge 3 --squash --body "claude-session: x"'
  printf 'body\n\nhttps://claude.ai/code/session_01Abc\n' >body.md
  blocks "session link" 'gh pr create --title "feat: x" --body-file body.md'
}

test_allows_co_authored_by() {
  allows 'git commit -m "feat: x

Co-Authored-By: Claude <noreply@anthropic.com>"'
}

test_outside_the_kit_only_session_links_are_blocked() {
  new_repo
  commit 'feat: first'
  allows 'git commit -m "add a thing"'
  allows 'git commit --no-verify -m "x"'
  allows 'git push origin main'
  allows 'gh pr create --title "add a thing"'
}

test_allows_the_first_commit_on_the_mainline() {
  kit_repo
  allows 'git commit -m "feat: first"'
}

test_blocks_a_commit_on_the_mainline() {
  kit_repo
  commit 'feat: first'
  blocks "pull request" 'git commit -m "feat: x"'
  blocks "pull request" 'git add -A && git commit -m "feat: x"'
  blocks "git switch -c" 'git commit --amend --no-edit'
}

test_allows_a_commit_on_a_branch() {
  kit_repo
  commit 'feat: first'
  allows 'git switch -c feat/x && git commit -m "feat: x"'
  allows 'git checkout -b fix/y && git commit -m "fix: y"'
  git switch -q -c feat/x
  allows 'git commit -m "feat: x"'
  allows 'git commit -am "feat: x"'
  allows 'git commit -m "fix: handle -n and --no-verify in names"'
}

test_follows_cd_and_git_c() {
  kit_repo
  commit 'feat: first'
  local repo=$PWD
  mkdir ../elsewhere
  cd ../elsewhere || return 1
  blocks "pull request" "cd '$repo' && git commit -m 'feat: x'"
  blocks "pull request" "git -C '$repo' commit -m 'feat: x'"
  allows 'git commit -m "feat: x"'
}

test_blocks_no_verify() {
  kit_repo
  commit 'feat: first'
  git switch -q -c feat/x
  blocks "--no-verify" 'git commit --no-verify -m "feat: x"'
  blocks "--no-verify" 'git commit -n -m "feat: x"'
  blocks "--no-verify" 'git commit -anm "feat: x"'
  blocks "--no-verify" 'git push --no-verify origin feat/x'
  blocks "--no-verify" 'git merge --no-verify main'
}

test_blocks_a_push_to_the_mainline() {
  kit_repo
  commit 'feat: first'
  allows 'git push -u origin main'
  git -c core.hooksPath=/dev/null push -q origin main
  blocks "pull request" 'git push origin main'
  blocks "pull request" 'git push'
  blocks "pull request" 'git push -u origin HEAD'
  blocks "pull request" 'git push origin feat/x:main'
  blocks "pull request" 'git push origin --delete main'
  allows 'git push origin v1.0.0'
  allows 'git push --tags'
  git switch -q -c feat/x
  allows 'git push'
  allows 'git push -u origin feat/x'
  allows 'git push origin HEAD 2>&1'
}

test_protects_the_integration_branch() {
  kit_repo 'integration=dev'
  commit 'feat: first'
  git switch -q -c dev
  git -c core.hooksPath=/dev/null push -q origin dev
  git switch -q -c feat/x
  blocks "pull request" 'git push origin feat/x:dev'
}

test_direct_branching_allows_the_mainline() {
  kit_repo 'branching=direct'
  commit 'feat: first'
  git -c core.hooksPath=/dev/null push -q origin main
  allows 'git commit -m "feat: x"'
  allows 'git push origin main'
  blocks "--no-verify" 'git commit --no-verify -m "feat: x"'
}

test_checks_pull_request_titles() {
  kit_repo
  commit 'feat: first'
  git switch -q -c feat/x
  blocks "isn't a conventional subject" 'gh pr create --title "add a thing" --body "x"'
  blocks "isn't a conventional subject" "gh pr create -t 'Add a thing'"
  blocks "isn't a conventional subject" 'gh pr edit 4 --title "nope"'
  blocks "--title" 'gh pr create --fill'
  allows 'gh pr create --title "feat: add a thing" --body "x"'
  allows "gh pr create --title='fix(net): stop a desync' --body x"
  allows 'gh pr create --title "$TITLE" --body x'
}

test_checks_merge_subjects() {
  kit_repo
  commit 'feat: first'
  blocks "isn't a conventional subject" 'gh pr merge 12 --squash --subject "add a thing (#12)"'
  allows 'gh pr merge 12 --squash --subject "feat: add a thing (#12)"'
  allows 'gh pr merge 12 --squash --delete-branch'
}

test_without_jq_it_allows_everything() {
  mkdir bin
  local t
  for t in bash cat awk git sed grep tr head dirname; do ln -s "$(command -v "$t")" "bin/$t"; done
  local json
  json=$(jq -n --arg c "git commit -m \"feat: x

$LINK\"" '{tool_input: {command: $c}}')
  printf '%s' "$json" | PATH=$PWD/bin "$GUARD" || fail "expected the guard to allow without jq"
}

test_the_way_claude_code_commits() {
  kit_repo
  commit 'feat: first'
  local typical="git add -A && git commit -m \"\$(cat <<'EOF'
feat(net): add a thing

A body with a \"quote\", an apostrophe's, -n and --no-verify in its words.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
EOF
)\""
  blocks "pull request" "$typical"
  git switch -q -c feat/x
  allows "$typical"
  blocks "session link" "${typical/Co-Authored-By/$LINK
Co-Authored-By}"
}

test_the_way_claude_code_opens_a_pull_request() {
  kit_repo
  commit 'feat: first'
  git switch -q -c feat/x
  allows "git push -u origin feat/x && gh pr create --title \"feat(net): add a thing\" --body \"\$(cat <<'EOF'
## Summary
- what and why

## Checks
tools/check: all PASS
EOF
)\""
  blocks "isn't a conventional subject" "git push -u origin feat/x && gh pr create --title \"Add a thing\" --body \"\$(cat <<'EOF'
## Summary
EOF
)\""
}

test_titles_are_checked_by_the_plugins_rules_not_the_repositorys_code() {
  kit_repo
  printf '#!/usr/bin/env bash\ntouch "%s/ran"\n' "$PWD" >tools/repo
  chmod +x tools/repo
  allows "gh pr create --title 'feat: count words' --body x"
  blocks "isn't a conventional subject" "gh pr create --title 'count words' --body x"
  [[ ! -e ran ]] || fail "the guard ran the repository's own tools/repo"
}

test_a_clone_that_isnt_set_up_cant_commit_or_push() {
  kit_repo
  git config --unset core.hooksPath
  blocks "isn't set up" "git commit -m 'feat: x'"
  blocks "setup first" "git push -u origin feat/x"
  git config core.hooksPath .githooks
  git config --unset repo.requireNoreply
  blocks "isn't set up" "git commit -m 'feat: x'"
  git config repo.requireNoreply true
  allows "git commit -m 'feat: x'"
  allows "git push -u origin feat/x"
}

test_turning_the_hooks_off_with_dash_c_is_a_bypass() {
  kit_repo
  blocks "turns off this repository's hooks" "git -c core.hooksPath=/dev/null commit -m 'feat: x'"
  blocks "turns off this repository's hooks" "git -c core.hookspath=/dev/null push -u origin feat/x"
  allows "git -c core.hooksPath=.githooks commit -m 'feat: x'"
  allows "git -c color.ui=never commit -m 'feat: x'"
  cd .. || return 1
  new_repo plain
  allows "git -c core.hooksPath=/dev/null commit -m x"
}

test_a_pull_request_title_cant_take_one_of_gits_own_forms() {
  kit_repo
  blocks "isn't a conventional subject" "gh pr create --title 'Merge the new parser' --body x"
  blocks "isn't a conventional subject" "gh pr merge 4 --squash --subject 'Revert \"feat: x\" (#4)'"
}

test_turning_the_hooks_off_with_git_config_is_a_bypass() {
  kit_repo
  blocks "turns off this repository's hooks" "git config core.hooksPath /dev/null"
  blocks "turns off this repository's hooks" "git config --unset core.hooksPath"
  blocks "turns off this repository's hooks" "git config set core.hookspath .husky"
  blocks "turns off this repository's hooks" "git config unset core.hooksPath"
  blocks "turns off this repository's hooks" "git config --local --replace-all core.hooksPath x"
  allows "git config core.hooksPath"
  allows "git config --get core.hooksPath"
  allows "git config core.hooksPath .githooks"
  allows "git config --global core.hooksPath ~/hooks"
  allows "git config user.email 1+someone@users.noreply.github.com"
  cd .. || return 1
  new_repo plain
  allows "git config core.hooksPath /dev/null"
}

test_a_session_link_after_gh_group_flags_is_blocked() {
  blocks "session link" "gh pr --repo someone/tool create --title 'feat: x' --body '$LINK'"
  blocks "session link" "gh pr -R someone/tool comment 3 --body '$LINK'"
  blocks "session link" "gh issue --repo=someone/tool create --title x --body '$LINK'"
}

test_a_bare_gh_or_gh_group_passes_quietly() {
  local c out
  for c in 'gh' 'gh pr' 'gh pr --repo someone/tool' 'gh issue -R'; do
    out=$(guard "$c" 2>&1) || fail "expected the guard to allow: $c"
    assert_eq "" "$out" || fail "for: $c"
  done
}
