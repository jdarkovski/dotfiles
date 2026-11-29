# tests/test_version.sh: version files, tools/repo version and next
# shellcheck shell=bash

rv() { tools/repo read-version "$1"; }
wv() { tools/repo write-version "$1" "$2"; }

test_cargo_package() {
  new_repo
  cat >Cargo.toml <<'EOF'
[package]
name = "tool"
version = "0.3.1"
edition = "2021"

[dependencies.serde]
version = "1.0"
features = ["derive"]
EOF
  assert_eq 0.3.1 "$(rv Cargo.toml)"
  wv Cargo.toml 0.4.0
  assert_eq 0.4.0 "$(rv Cargo.toml)"
  assert_eq 'version = "0.4.0"' "$(sed -n 3p Cargo.toml)"
  assert_eq 'version = "1.0"' "$(sed -n 7p Cargo.toml)"
}

test_cargo_workspace_package() {
  new_repo
  cat >Cargo.toml <<'EOF'
[package]
name = "app"
version.workspace = true

[workspace]
members = ["crates/a"]

[workspace.package]
version = "1.2.0"
edition = "2021"

[workspace.dependencies]
a = { path = "crates/a", version = "1.2.0" }
EOF
  assert_eq 1.2.0 "$(rv Cargo.toml)"
  wv Cargo.toml 1.3.0
  assert_eq 1.3.0 "$(rv Cargo.toml)"
  assert_eq 'version.workspace = true' "$(sed -n 3p Cargo.toml)"
  assert_eq 'version = "1.3.0"' "$(sed -n 9p Cargo.toml)"
  assert_eq 'a = { path = "crates/a", version = "1.2.0" }' "$(sed -n 13p Cargo.toml)"
}

test_cargo_crlf() {
  new_repo
  printf '[package]\r\nname = "tool"\r\nversion = "0.1.0"\r\n' >Cargo.toml
  assert_eq 0.1.0 "$(rv Cargo.toml)"
  wv Cargo.toml 0.2.0
  assert_eq "$(printf 'version = "0.2.0"\r')" "$(sed -n 3p Cargo.toml)"
}

test_package_json() {
  new_repo
  cat >package.json <<'EOF'
{
  "name": "web",
  "version": "2.0.1",
  "private": true,
  "config": { "version": "9.9.9" }
}
EOF
  assert_eq 2.0.1 "$(rv package.json)"
  wv package.json 2.1.0
  assert_eq 2.1.0 "$(rv package.json)"
  assert_eq '  "version": "2.1.0",' "$(sed -n 3p package.json)"
  assert_eq '  "config": { "version": "9.9.9" }' "$(sed -n 5p package.json)"
}

test_pyproject() {
  new_repo
  cat >pyproject.toml <<'EOF'
[build-system]
requires = ["hatchling"]

[project]
name = "tool"
version = "0.2.0"

[tool.ruff]
target-version = "py312"
EOF
  assert_eq 0.2.0 "$(rv pyproject.toml)"
  wv pyproject.toml 0.3.0
  assert_eq 'version = "0.3.0"' "$(sed -n 6p pyproject.toml)"
  assert_eq 'target-version = "py312"' "$(sed -n 9p pyproject.toml)"
}

test_pyproject_poetry() {
  new_repo
  printf '[tool.poetry]\nname = "tool"\nversion = "0.5.0"\n' >pyproject.toml
  assert_eq 0.5.0 "$(rv pyproject.toml)"
  wv pyproject.toml 0.5.1
  assert_eq 0.5.1 "$(rv pyproject.toml)"
}

test_project_godot() {
  new_repo
  cat >project.godot <<'EOF'
config_version=5

[application]

config/name="Game"
config/version="0.15.0"
run/main_scene="res://main.tscn"
EOF
  assert_eq 0.15.0 "$(rv project.godot)"
  wv project.godot 0.16.0
  assert_eq 'config/version="0.16.0"' "$(sed -n 6p project.godot)"
  assert_eq 'config_version=5' "$(sed -n 1p project.godot)"
}

test_project_godot_without_a_version() {
  new_repo
  printf 'config_version=5\n\n[application]\n\nconfig/name="Game"\nrun/main_scene="res://main.tscn"\n' >project.godot
  assert_fails rv project.godot
  wv project.godot 0.0.0
  assert_eq 'config/version="0.0.0"' "$(sed -n 6p project.godot)"
  assert_eq 0.0.0 "$(rv project.godot)"
}

test_export_presets() {
  new_repo
  cat >export_presets.cfg <<'EOF'
[preset.0]

name="Windows Desktop"
platform="Windows Desktop"

[preset.0.options]

application/file_version="0.15.0.0"
application/product_version="0.15.0.0"

[preset.1]

name="Linux"
platform="Linux"

[preset.2]

name="macOS"
platform="macOS"

[preset.2.options]

application/short_version="0.15.0"
application/version="0.15.0"
application/min_macos_version_arm64="11.00"
application/min_macos_version_x86_64="10.15"
EOF
  assert_eq 0.15.0 "$(rv export_presets.cfg)"
  wv export_presets.cfg 0.16.0
  assert_eq 0.16.0 "$(rv export_presets.cfg)"
  assert_eq 'application/file_version="0.16.0.0"' "$(sed -n 8p export_presets.cfg)"
  assert_eq 'application/product_version="0.16.0.0"' "$(sed -n 9p export_presets.cfg)"
  assert_eq 'application/short_version="0.16.0"' "$(sed -n 23p export_presets.cfg)"
  assert_eq 'application/version="0.16.0"' "$(sed -n 24p export_presets.cfg)"
  assert_eq 'application/min_macos_version_arm64="11.00"' "$(sed -n 25p export_presets.cfg)"
  assert_eq 'application/min_macos_version_x86_64="10.15"' "$(sed -n 26p export_presets.cfg)"
}

test_export_presets_that_disagree() {
  new_repo
  printf '[preset.0.options]\n\napplication/file_version="0.14.0.0"\n\n[preset.2.options]\n\napplication/version="0.15.0"\n' >export_presets.cfg
  local out
  out=$(rv export_presets.cfg 2>&1) && fail "expected a failure"
  assert_contains "$out" "0.14.0"
}

test_version_file() {
  new_repo
  printf '0.1.0\n' >VERSION
  assert_eq 0.1.0 "$(rv VERSION)"
  wv VERSION 0.2.0
  assert_eq 0.2.0 "$(cat VERSION)"
  printf '0.3.0\r\n' >VERSION
  assert_eq 0.3.0 "$(rv VERSION)"
}

test_version_files_in_a_folder() {
  new_repo
  mkdir game
  printf '[application]\n\nconfig/version="1.0.0"\n' >game/project.godot
  assert_eq 1.0.0 "$(rv game/project.godot)"
}

test_unknown_version_files() {
  new_repo
  touch setup.cfg
  local out
  out=$(rv setup.cfg 2>&1) && fail "expected a failure"
  assert_contains "$out" "doesn't know how to read setup.cfg"
}

test_version_is_the_newest_tag() {
  new_repo
  commit 'feat: a'
  git tag v0.9.0
  commit 'feat: b'
  git tag v1.0.0
  git tag v1.1.0-rc.1
  git switch -q -c other
  commit 'feat: c'
  git tag v2.0.0
  git switch -q main
  assert_eq 1.0.0 "$(tools/repo version)"
}

test_version_falls_back_to_the_version_files() {
  new_repo
  commit 'feat: a'
  assert_eq 0.0.0 "$(tools/repo version)"
  conf 'version_files=Cargo.toml VERSION'
  printf '[package]\nversion = "0.4.0"\n' >Cargo.toml
  printf '0.4.0\n' >VERSION
  assert_eq 0.4.0 "$(tools/repo version)"
}

# next_after <tag or none> <subject>...: tools/repo next in a fresh repository, after a first commit
# tagged <tag> (none: no first commit, no tag) and a commit for each subject
next_after() {
  local tag=$1 s dir
  shift
  dir=$(mktemp -d "$PWD/r.XXXXXX")
  (
    new_repo "$dir"
    if [[ $tag != none ]]; then
      commit 'feat: start'
      git tag "$tag"
    fi
    for s in "$@"; do commit "$s"; done
    tools/repo next
  )
}

test_next_before_one_point_oh() {
  assert_eq 0.3.1 "$(next_after v0.3.0 'fix: a')"
  assert_eq 0.3.1 "$(next_after v0.3.0 'perf: a' 'docs: b')"
  assert_eq 0.4.0 "$(next_after v0.3.0 'fix: a' 'feat: b')"
  assert_eq 0.4.0 "$(next_after v0.3.0 'feat!: a')"
  assert_eq 0.4.0 "$(next_after v0.3.0 "$(printf 'fix: a\n\nBREAKING CHANGE: the save format changed')")"
}

test_next_from_one_point_oh() {
  assert_eq 1.2.4 "$(next_after v1.2.3 'fix: a')"
  assert_eq 1.2.4 "$(next_after v1.2.3 'perf(net): a')"
  assert_eq 1.3.0 "$(next_after v1.2.3 'fix: a' 'feat: b (#12)')"
  assert_eq 2.0.0 "$(next_after v1.2.3 'feat(ui)!: a (#13)')"
  assert_eq 2.0.0 "$(next_after v1.2.3 'refactor!: a')"
  assert_eq 2.0.0 "$(next_after v1.2.3 "$(printf 'fix: a\n\nBREAKING CHANGE: the save format changed')")"
  assert_eq 2.0.0 "$(next_after v1.2.3 "$(printf 'fix: a\n\nBREAKING-CHANGE: the save format changed')")"
}

test_next_from_nothing_is_0_1_0() {
  assert_eq 0.1.0 "$(next_after none 'fix: a')"
  assert_eq 0.1.0 "$(next_after none 'feat!: a')"
}

test_next_without_releasable_changes() {
  local out status=0
  out=$(next_after v1.0.0 'chore: a' 'docs: b' 'ci: c' "Merge branch 'x'" 'Revert "feat: x"') || status=$?
  assert_eq 1 "$status"
  assert_eq "" "$out"
}

test_next_ignores_commits_before_the_tag() {
  assert_eq 1.0.1 "$(next_after v1.0.0 'fix: a')"
}

test_next_from_a_version_file() {
  new_repo
  conf 'version_files=VERSION'
  printf '1.0.0\n' >VERSION
  commit 'fix: a'
  assert_eq 1.0.1 "$(tools/repo next)"
}

test_next_refuses_a_version_that_isnt_semver() {
  new_repo
  conf 'version_files=VERSION'
  printf '1.2\n' >VERSION
  commit 'fix: a'
  local out
  out=$(tools/repo next 2>&1) && fail "expected a failure"
  assert_contains "$out" "X.Y.Z"
}
