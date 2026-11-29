# tests/test_templates.sh: the skeletons in templates/ that Claude fills, and the stacks' CI steps
# shellcheck shell=bash

T=$PLUGIN/templates
SKELETONS="README.md CONTRIBUTING.md CHANGELOG.md CLAUDE.md AGENTS.md SECURITY.md SUPPORT.md CODE_OF_CONDUCT.md
  pull_request_template.md ISSUE_TEMPLATE/bug.yml ISSUE_TEMPLATE/feature.yml ISSUE_TEMPLATE/config.yml
  CODEOWNERS dependabot.yml check.yml"

# in_order <file> <line>...: the lines are in the file, in that order
in_order() {
  local file=$1 line n last=0
  shift
  for line; do
    n=$(grep -n -F -x -- "$line" "$file" | head -n 1 | cut -d: -f1)
    [[ -n $n ]] || fail "$(basename "$file") has no line [$line]"
    ((n > last)) || fail "$(basename "$file"): [$line] is out of order"
    last=$n
  done
}

test_every_skeleton_starts_with_its_note() {
  local f
  for f in $SKELETONS; do
    [[ -f $T/$f ]] || fail "templates/$f is missing"
    head -n 1 "$T/$f" | grep -Eq '^(<!--|#) repo-kit: ' || fail "templates/$f doesn't start with a repo-kit note"
  done
}

test_contributing_has_its_sections() {
  in_order "$T/CONTRIBUTING.md" "## Setting up a clone" "## Branches" "## Commits" "## Changelog" "## Versions" \
    "## Checks" "## Pull requests" "## Code" "## Done means"
  local text
  text=$(cat "$T/CONTRIBUTING.md")
  assert_contains "$text" "git config core.hooksPath .githooks"
  assert_contains "$text" "| \`feat\` |"
  assert_contains "$text" "| Commits since the last release | Before 1.0 | From 1.0 on |"
  assert_contains "$text" "tools/repo release"
  assert_contains "$text" "tools/repo publish"
  assert_contains "$text" "Claude-Session:"
  assert_contains "$text" "--no-verify"
}

test_claude_md_imports_the_rules_then_adds_its_own() {
  in_order "$T/CLAUDE.md" "@CONTRIBUTING.md" "## Rules for the agent" "## The project"
  local text
  text=$(cat "$T/CLAUDE.md")
  assert_contains "$text" "Claude-Session:"
  assert_contains "$text" "Co-Authored-By:"
  assert_contains "$text" "personal email"
  assert_contains "$text" "--no-verify"
  assert_contains "$text" "gh pr checks --watch"
  assert_contains "$text" "/ship"
  assert_contains "$text" "Stop and ask"
  assert_contains "$text" "Run \`tools/check\` before calling anything done."
}

test_agents_md_points_at_both() {
  assert_contains "$(cat "$T/AGENTS.md")" "(CLAUDE.md)"
  assert_contains "$(cat "$T/AGENTS.md")" "(CONTRIBUTING.md)"
}

test_the_changelog_is_keep_a_changelogs() {
  assert_contains "$(cat "$T/CHANGELOG.md")" "[Keep a Changelog](https://keepachangelog.com/en/1.1.0/)"
  assert_contains "$(cat "$T/CHANGELOG.md")" "[Semantic Versioning](https://semver.org/spec/v2.0.0.html)"
  assert_eq "## [Unreleased]" "$(grep . "$T/CHANGELOG.md" | tail -n 1)"
}

test_the_code_of_conduct_is_the_covenant() {
  local text
  text=$(cat "$T/CODE_OF_CONDUCT.md")
  assert_eq "# Contributor Covenant Code of Conduct" "$(sed -n 2p "$T/CODE_OF_CONDUCT.md")"
  assert_eq 1 "$(sed 1d "$T/CODE_OF_CONDUCT.md" | grep -o '{{contact}}' | wc -l | tr -d ' ')"
  assert_not_contains "$text" "[INSERT"
  assert_contains "$text" "version 2.1"
}

test_the_pull_request_body_never_marks_a_break() {
  in_order "$T/pull_request_template.md" "## What and why" "## Changelog" "## Review" "## Checks"
  assert_fails grep -Eq '^BREAKING[ -]CHANGE:' "$T/pull_request_template.md"
  # a squash commit carries the body: a feat with it is a minor release, never a major one
  new_repo
  commit 'feat: first'
  git tag v1.0.0
  { printf 'feat: add a thing (#3)\n\n'; cat "$T/pull_request_template.md"; } >../message
  git -c core.hooksPath=/dev/null commit -q --allow-empty -F ../message
  assert_eq 1.1.0 "$(tools/repo next)"
}

test_the_check_workflow() {
  local text
  text=$(cat "$T/check.yml")
  assert_contains "$text" "uses: actions/checkout@v7"
  assert_contains "$text" "fetch-depth: 0"
  assert_contains "$text" "  check:"
  assert_contains "$text" "run: tools/check"
  assert_contains "$text" "{{toolchain steps"
}

test_every_stacks_steps_fit_the_check_workflow() {
  local ci
  for ci in "$PLUGIN"/stacks/*/ci.yml; do
    if awk 'NF && !/^      /' "$ci" | grep -q .; then fail "$ci has lines that aren't steps under jobs.check.steps"; fi
  done
}

test_dependabot_keeps_subjects_conventional() {
  local text
  text=$(cat "$T/dependabot.yml")
  assert_contains "$text" "package-ecosystem: github-actions"
  assert_contains "$text" "interval: weekly"
  assert_contains "$text" "prefix: ci"
  assert_contains "$text" "prefix: build"
  assert_contains "$text" "include: scope"
}

test_the_issue_forms() {
  assert_contains "$(cat "$T/ISSUE_TEMPLATE/config.yml")" "blank_issues_enabled: false"
  assert_contains "$(cat "$T/ISSUE_TEMPLATE/config.yml")" "/security/policy"
  assert_contains "$(cat "$T/ISSUE_TEMPLATE/bug.yml")" "labels: [bug]"
  assert_contains "$(cat "$T/ISSUE_TEMPLATE/feature.yml")" "labels: [enhancement]"
  assert_contains "$(cat "$T/CODEOWNERS")" "* @{{owner}}"
}

test_the_public_documents() {
  assert_contains "$(cat "$T/SECURITY.md")" "/security/advisories/new"
  assert_contains "$(cat "$T/SUPPORT.md")" "(SECURITY.md)"
  assert_contains "$(cat "$T/README.md")" "/actions/workflows/check.yml/badge.svg"
  assert_contains "$(cat "$T/README.md")" "(CONTRIBUTING.md)"
}
