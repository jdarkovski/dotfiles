# tests/test_release.sh: tools/repo release, publish, changelog-section and github-url
# shellcheck shell=bash

CHANGELOG_HEAD='# Changelog

All notable changes to this project are documented here.
'

# setup_release [branching]: a repository with a GitHub origin, version files at 0.0.0, a changelog with
# entries under [Unreleased] (and an empty group), and one feat commit
setup_release() {
  new_repo
  conf 'version_files=Cargo.toml VERSION' "branching=${1:-feature}"
  printf '[package]\nname = "tool"\nversion = "0.0.0"\n' >Cargo.toml
  printf '0.0.0\n' >VERSION
  cat >CHANGELOG.md <<EOF
$CHANGELOG_HEAD
## [Unreleased]

### Added

- A first thing.

### Changed

### Fixed

- A bug.
EOF
  git remote add origin git@github.com:someone/tool.git
  commit 'feat: a first thing'
}

# add_entry <text>: adds an Added entry under [Unreleased]
add_entry() {
  awk -v entry="$1" '{ print } /^## \[Unreleased\]/ { print ""; print "### Added"; print ""; print "- " entry }' \
    CHANGELOG.md >CHANGELOG.tmp
  mv CHANGELOG.tmp CHANGELOG.md
}

# refuses_unchanged <needle> <command...>: the command fails saying needle, and HEAD, the branches and
# the tree are as they were
refuses_unchanged() {
  local needle=$1 out head branch branches status diff
  shift
  head=$(git rev-parse HEAD)
  branch=$(git branch --show-current)
  branches=$(git branch --list)
  status=$(git status --porcelain)
  diff=$(git diff)
  if out=$("$@" 2>&1); then fail "expected a refusal: $*"; fi
  assert_contains "$out" "$needle"
  assert_eq "$head" "$(git rev-parse HEAD)"
  assert_eq "$branch" "$(git branch --show-current)"
  assert_eq "$branches" "$(git branch --list)"
  assert_eq "$status" "$(git status --porcelain)"
  assert_eq "$diff" "$(git diff)"
}

FIRST_RELEASE='## [Unreleased]

## [0.1.0] - DATE

### Added

- A first thing.

### Fixed

- A bug.'

test_release_in_feature_mode() {
  setup_release
  local out
  out=$(tools/repo release 2>&1) || fail "release failed: $out"
  assert_eq 0.1.0 "$out"
  assert_eq chore/release-0.1.0 "$(git branch --show-current)"
  assert_eq 'chore(release): 0.1.0' "$(git log -1 --format=%s)"
  assert_eq "$(printf 'CHANGELOG.md\nCargo.toml\nVERSION')" "$(git show --name-only --format= HEAD | LC_ALL=C sort)"
  assert_eq "" "$(git status --porcelain)"
  assert_eq "$CHANGELOG_HEAD
${FIRST_RELEASE/DATE/$(date +%F)}

[Unreleased]: https://github.com/someone/tool/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/someone/tool/releases/tag/v0.1.0" "$(cat CHANGELOG.md)"
  assert_eq 0.1.0 "$(tools/repo read-version Cargo.toml)"
  assert_eq 0.1.0 "$(cat VERSION)"
}

test_a_second_release_updates_the_links() {
  setup_release
  tools/repo release >/dev/null
  git switch -q main
  git merge -q --ff-only chore/release-0.1.0
  git tag v0.1.0
  add_entry 'A second thing.'
  commit 'feat: a second thing'
  assert_eq 0.2.0 "$(tools/repo release)"
  local today
  today=$(date +%F)
  assert_eq "$CHANGELOG_HEAD
## [Unreleased]

## [0.2.0] - $today

### Added

- A second thing.

${FIRST_RELEASE#'## [Unreleased]

'}

[Unreleased]: https://github.com/someone/tool/compare/v0.2.0...HEAD
[0.2.0]: https://github.com/someone/tool/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/someone/tool/releases/tag/v0.1.0" "$(sed "s/0.1.0] - $today/0.1.0] - DATE/" CHANGELOG.md)"
}

test_release_in_direct_mode() {
  setup_release direct
  assert_eq 0.1.0 "$(tools/repo release)"
  assert_eq main "$(git branch --show-current)"
  assert_eq 'chore(release): 0.1.0' "$(git log -1 --format=%s)"
}

test_release_with_a_version() {
  setup_release
  assert_eq 1.0.0 "$(tools/repo release 1.0.0)"
  assert_contains "$(cat CHANGELOG.md)" "## [1.0.0] - $(date +%F)"
}

test_release_refuses_when_the_repository_releases_its_own_way() {
  setup_release
  conf 'release=own'
  commit 'chore: releases of its own'
  refuses_unchanged "release=own" tools/repo release
  refuses_unchanged "release=own" tools/repo publish
  conf 'changelog=generated'
  commit 'chore: a generated changelog'
  refuses_unchanged "changelog=generated" tools/repo release
}

test_release_refuses_a_dirty_tree() {
  setup_release
  echo more >>VERSION
  refuses_unchanged "uncommitted" tools/repo release
}

test_release_refuses_off_the_mainline() {
  setup_release
  git switch -q -c feat/x
  refuses_unchanged "starts on main" tools/repo release
}

test_release_refuses_a_mainline_behind_origin() {
  setup_release
  commit 'fix: on origin'
  git update-ref refs/remotes/origin/main HEAD
  git reset -q --hard HEAD~1
  refuses_unchanged "behind origin/main" tools/repo release
}

test_release_refuses_without_an_unreleased_section() {
  setup_release
  printf '%s\n## [0.1.0] - 2026-01-01\n\n- Old.\n' "$CHANGELOG_HEAD" >CHANGELOG.md
  commit 'docs: no unreleased section'
  refuses_unchanged "no ## [Unreleased]" tools/repo release 0.2.0
}

test_release_refuses_an_empty_unreleased_section() {
  setup_release
  printf '%s\n## [Unreleased]\n\n### Added\n\n### Fixed\n' "$CHANGELOG_HEAD" >CHANGELOG.md
  commit 'docs: nothing unreleased'
  refuses_unchanged "nothing under ## [Unreleased]" tools/repo release
}

test_release_refuses_a_version_not_above_the_current_one() {
  setup_release
  git tag v0.3.0
  commit 'feat: more'
  refuses_unchanged "isn't above" tools/repo release 0.2.0
  refuses_unchanged "isn't above" tools/repo release 0.3.0
  refuses_unchanged "isn't a version" tools/repo release 1.0
}

test_release_refuses_when_no_release_is_due() {
  setup_release
  git tag v0.1.0
  commit 'docs: words'
  refuses_unchanged "no release is due" tools/repo release
}

test_release_keeps_crlf() {
  setup_release
  awk '{ printf "%s\r\n", $0 }' CHANGELOG.md >CHANGELOG.tmp
  mv CHANGELOG.tmp CHANGELOG.md
  commit 'docs: crlf'
  assert_eq 0.1.0 "$(tools/repo release)"
  assert_eq 0 "$(grep -vc "$(printf '\r')\$" CHANGELOG.md)"
  assert_contains "$(tr -d '\r' <CHANGELOG.md)" "${FIRST_RELEASE/DATE/$(date +%F)}"
}

test_changelog_section() {
  setup_release
  tools/repo release >/dev/null
  assert_eq "$(printf '### Added\n\n- A first thing.\n\n### Fixed\n\n- A bug.')" "$(tools/repo changelog-section 0.1.0)"
  assert_fails tools/repo changelog-section 0.9.0
}

test_github_urls() {
  new_repo
  local url
  for url in git@github.com:o/r.git https://github.com/o/r https://github.com/o/r.git \
    https://www.github.com/o/r.git ssh://git@github.com/o/r.git https://someone@github.com/o/r.git; do
    git remote remove origin 2>/dev/null || true
    git remote add origin "$url"
    assert_eq https://github.com/o/r "$(tools/repo github-url)"
  done
  git remote set-url origin git@github.com:o/my.repo.git
  assert_eq https://github.com/o/my.repo "$(tools/repo github-url)"
  git remote set-url origin ../origin.git
  assert_fails tools/repo github-url
}

test_publish_tags_and_pushes() {
  setup_release direct
  git init -q --bare ../origin.git
  git remote set-url origin ../origin.git
  tools/repo release >/dev/null
  git push -q origin main
  assert_eq 0.1.0 "$(tools/repo publish 2>/dev/null)"
  assert_eq tag "$(git cat-file -t v0.1.0)"
  assert_eq "$(git rev-parse HEAD)" "$(git --git-dir=../origin.git rev-parse 'v0.1.0^{commit}')"
  refuses_unchanged "tagged already" tools/repo publish
}

test_publish_makes_a_github_release() {
  setup_release direct
  git init -q --bare ../origin.git
  git config url."$(cd .. && pwd)/origin.git".pushInsteadOf git@github.com:someone/tool.git
  mkdir ../bin
  cat >../bin/gh <<'EOF'
#!/usr/bin/env bash
if [[ $1 == auth ]]; then exit 0; fi
printf '%s\n' "$*" >>"$GH_LOG"
while (($#)); do
  if [[ $1 == --notes-file ]]; then cp "$2" "$GH_LOG.notes"; fi
  shift
done
EOF
  chmod +x ../bin/gh
  tools/repo release >/dev/null
  git push -q origin main
  PATH=$(cd .. && pwd)/bin:$PATH GH_LOG=$(cd .. && pwd)/gh.log tools/repo publish >/dev/null 2>&1
  assert_contains "$(cat ../gh.log)" "release create v0.1.0 --title 0.1.0 --notes-file"
  assert_contains "$(cat ../gh.log)" "--verify-tag"
  assert_eq "$(tools/repo changelog-section 0.1.0)" "$(cat ../gh.log.notes)"
}

test_publish_refuses_off_the_mainline() {
  setup_release
  tools/repo release >/dev/null
  refuses_unchanged "runs on main" tools/repo publish
}

test_publish_refuses_version_files_that_disagree() {
  setup_release direct
  tools/repo release >/dev/null
  printf '0.0.9\n' >VERSION
  commit 'chore: a stray version'
  refuses_unchanged "VERSION" tools/repo publish
}

test_release_with_narrow_types_and_scopes() {
  setup_release direct
  conf 'version_files=Cargo.toml VERSION' 'branching=direct' 'types=feat fix' 'scopes=cli'
  commit 'feat(cli): narrower rules'
  local out
  out=$(tools/repo release 2>&1) || fail "release failed: $out"
  assert_eq "chore(release): 0.1.0" "$(git log -1 --format=%s)"
}

test_release_refuses_a_version_file_git_doesnt_track() {
  setup_release direct
  git rm -q --cached VERSION
  printf 'VERSION\n' >.gitignore
  commit 'chore: keep VERSION out of git'
  refuses_unchanged "VERSION, which git doesn't track" tools/repo release
}

test_publish_tags_the_release_commit_not_what_merged_after_it() {
  setup_release direct
  git init -q --bare ../origin.git
  git remote set-url origin ../origin.git
  tools/repo release >/dev/null
  local release
  release=$(git rev-parse HEAD)
  add_entry 'A second thing.'
  commit 'feat: a second thing'
  git push -q origin main
  assert_eq 0.1.0 "$(tools/repo publish 2>/dev/null)"
  assert_eq "$release" "$(git rev-parse 'v0.1.0^{commit}')"
  assert_eq 0.2.0 "$(tools/repo next)"
}
