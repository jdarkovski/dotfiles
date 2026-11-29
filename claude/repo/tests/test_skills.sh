# tests/test_skills.sh: the skills' frontmatter, and that every path and command they name exists
# shellcheck shell=bash
# shellcheck disable=SC2016 # literal backticks in single quotes are on purpose here

SKILLS=$PLUGIN/skills

# skill_files: every SKILL.md and reference file
skill_files() { find "$SKILLS" -name '*.md' -type f | LC_ALL=C sort; }

test_the_four_skills_have_their_frontmatter() {
  local s f
  for s in new adopt work release; do
    f=$SKILLS/$s/SKILL.md
    [[ -f $f ]] || fail "skills/$s/SKILL.md is missing"
    assert_eq "---" "$(sed -n 1p "$f")"
    assert_eq "name: $s" "$(sed -n 2p "$f")"
    sed -n 3p "$f" | grep -q '^description: Use ' || fail "skills/$s: line 3 isn't a description that says when to use it"
    assert_eq "---" "$(sed -n 4p "$f")"
  done
}

test_every_path_a_skill_names_exists() {
  local f p stack checked=0
  while IFS= read -r f; do
    while IFS= read -r p; do
      checked=$((checked + 1))
      if [[ $p == *'<stack>'* ]]; then
        for stack in "$PLUGIN"/stacks/*/; do
          stack=$(basename "$stack")
          [[ -e $PLUGIN/${p//<stack>/$stack} ]] || fail "${f#"$PLUGIN"/} names <plugin>/$p, which the $stack stack lacks"
        done
      else
        [[ -e $PLUGIN/$p ]] || fail "${f#"$PLUGIN"/} names <plugin>/$p, which doesn't exist"
      fi
    done < <(grep -o '<plugin>/[^` )]*' "$f" | sed -e 's|^<plugin>/||' -e 's/[.,:;]*$//')
  done < <(skill_files)
  ((checked > 5)) || fail "only $checked paths named: the skills should name the plugin's files as <plugin>/…"
}

test_every_command_a_skill_names_exists() {
  local f sub
  while IFS= read -r f; do
    while IFS= read -r sub; do
      grep -qE "^  $sub\) " "$PLUGIN/bin/repo-kit" || fail "${f#"$PLUGIN"/} names repo-kit $sub, which isn't one of its commands"
    done < <(grep -o -E '(`|^ *)repo-kit( -C [^ ]+)? [a-z-]+' "$f" | awk '{print $NF}' | sort -u)
    while IFS= read -r sub; do
      grep -qE "^  $sub\)" "$PLUGIN/kit/tools/repo" || fail "${f#"$PLUGIN"/} names tools/repo $sub, which isn't one of its commands"
    done < <(grep -o -E '(`|^ *)tools/repo [a-z-]+' "$f" | awk '{print $NF}' | sort -u)
  done < <(skill_files)
}

test_work_briefs_one_fresh_reviewer() {
  local text
  text=$(cat "$SKILLS/work/SKILL.md")
  assert_contains "$text" "CONTRIBUTING.md"
  assert_contains "$text" "CLAUDE.md"
  assert_contains "$text" "most serious first"
  assert_contains "$text" "nothing of your reasoning"
  assert_contains "$text" "gh pr checks"
  assert_contains "$text" "/ship"
  assert_contains "$text" "/steward"
}

test_no_skill_puts_a_session_link_anywhere() {
  local f
  while IFS= read -r f; do
    if grep -n -i -E 'claude\.ai/code/session_[A-Za-z0-9]' "$f"; then fail "${f#"$PLUGIN"/} holds a real-looking session link"; fi
  done < <(skill_files)
}

test_the_status_step_allows_files_left_out_on_purpose() {
  local s
  for s in new adopt; do
    assert_contains "$(cat "$SKILLS/$s/SKILL.md")" "goes without on purpose"
  done
}

test_work_sets_a_fresh_clone_up_first() {
  assert_contains "$(cat "$SKILLS/work/SKILL.md")" '`repo-kit setup`'
}

test_adopt_says_what_happens_to_the_repositorys_own_hooks() {
  assert_contains "$(cat "$SKILLS/adopt/SKILL.md")" ".githooks/<name>.local"
}
