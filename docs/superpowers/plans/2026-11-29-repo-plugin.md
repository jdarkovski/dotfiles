# The `repo` plugin: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.
>
> This plan runs **inline** with superpowers:executing-plans: the owner allows no subagents, except the
> one reviewer before a merge that the spec describes.

**Goal:** A `repo` plugin in the dotfiles that sets up new repositories and adopts existing ones with a
full professional setup, keeps them on their rules with a kit each repository carries, and never lets a
session link into a commit or pull request.

**Architecture:** `kit/` holds the files copied verbatim into repositories (`tools/repo`, the git
hooks, the rules workflow); `bin/repo-kit` installs, updates and inspects them and applies GitHub
settings; `templates/` and `stacks/` hold what Claude fills in per repository; four skills drive the
flows; a `PreToolUse` hook guards Claude's own git commands. The dotfiles gain the plugin and
`attribution.sessionUrl: false`.

**Tech Stack:** bash (written for bash 3.2: no `mapfile`, associative arrays, `${x,,}`, `|&`, `sed -i`
or GNU-only flags), POSIX awk, sed, grep, git, `gh` for GitHub steps, jq only on Claude's side.

**Spec:** `docs/superpowers/specs/2026-11-29-repo-plugin-design.md`

## Global Constraints

- Plugin root: `~/dotfiles/claude/repo`, in the `dotfiles` marketplace (`claude/.claude-plugin/marketplace.json`).
- Kit scripts need nothing beyond bash, git, sed, awk, grep; no jq; never `sed -i` (write a temp file, then `mv`).
- Session links: `Claude-Session:` trailers and `claude.ai/code/session` URLs, matched case-insensitively. `Co-Authored-By:` is allowed.
- Commit subject: `type(scope)!: subject`, at most 100 characters including a trailing ` (#N)`; mood not enforced.
- Default types: `feat fix perf refactor test docs build ci chore revert`. Release commit: `chore(release): X.Y.Z`.
- Versions: the spec's table (breaking: minor before 1.0, major from 1.0; any `feat`: minor; only `fix`/`perf`: patch; else none). From `0.0.0`, any releasable change gives `0.1.0`.
- Release branch: `chore/release-X.Y.Z`. Tag: annotated `vX.Y.Z` (signed by the owner's git config).
- Documents: British English, in a plain, direct voice, no placeholders left.
- New repositories in `~/projects/<name>`. Every touched clone: `core.hooksPath=.githooks`, `repo.requireNoreply=true`, `user.email` = `<id>+<login>@users.noreply.github.com`.
- Nothing outward (creating a GitHub repository, changing settings, publishing) without the owner's yes in that session.
- No commits during execution (the owner's standing rule: commit when asked); offered at the end as conventional commits.

## Review Focus

1. **CRLF messages and files.** A commit message or CHANGELOG.md with Windows line endings is read as if it had LF ones, not refused for a stray `\r`. Test in Tasks 1 and 4.
2. **A mainline that isn't `main`** (`master`, from `repo.conf`'s `mainline`): every rule follows the config. Test in Tasks 2 and 5.
3. **CI's checkout:** a shallow clone or a detached HEAD (GitHub's pull-request merge ref) makes `check` use `GITHUB_BASE_REF` and say what it skipped, never crash; the workflows fetch full history. Test in Task 5.
4. **A repository path with spaces** (`~/My project`): every script quotes paths. Test in Task 6.
5. **A missing or malformed `## [Unreleased]`:** `release` stops with a message naming the problem, and changes nothing. Test in Task 4.

---

### Task 1: Plugin skeleton, test harness and commit-message rules

**Files:**
- Create: `claude/repo/.claude-plugin/plugin.json`, `claude/repo/kit/VERSION` (`1`), `claude/repo/kit/tools/repo`, `claude/repo/kit/githooks/commit-msg`
- Test: `claude/repo/tests/run`, `claude/repo/tests/lib.sh`, `claude/repo/tests/test_commit_msg.sh`

**Interfaces:**
- Produces, in `kit/tools/repo` (dispatch on `$1`):
  - `tools/repo conf <key>`: prints the value from `.github/repo.conf` (inline `#` comments and surrounding space stripped), or the default: `mainline=main branching=feature merge=claude changelog=manual release=kit audience=users types=<defaults> scopes= integration= version_files= changelog_paths= visibility=private kit=0`.
  - `tools/repo subject-ok <subject>`: exit 0 when the subject passes the rules, else prints why and exits 1.
  - `tools/repo commit-msg <file>`: exit 0 or prints the problem and exits 1. Internally `check_message <text>` (subject, blank second line, session links) and, when `git config --bool repo.requireNoreply` is true, the author email from `git var GIT_AUTHOR_IDENT`.
- Produces, in `tests/lib.sh`: `new_repo [dir]` (temp git repo on `main`, local `user.name`/`user.email`, `commit.gpgsign=false`, `tag.gpgsign=false`, kit copied in), `assert_ok`, `assert_fails`, `assert_eq <want> <got>`, `assert_contains <haystack> <needle>`. `tests/run [file…]` runs every `test_*` function in a subshell in its own temp dir and prints PASS/FAIL per test, exiting 1 on any failure.

- [ ] **Step 1: Write the failing tests** in `tests/test_commit_msg.sh`:
  - accepts: `feat: add a thing`, `fix(net): stop a desync` (scopes empty), `feat(ui)!: new layout`, `chore(release): 1.2.0`, `feat: health and a sword (#15)`, `Merge branch 'x'`, `Revert "feat: x"`, `fixup! feat: x`; a message whose comment lines (`# …`) and scissors section would otherwise break the rules; a CRLF message `feat: x\r\n\r\nbody\r\n`.
  - refuses: `Feature: x`, `feat:x`, `feat (ui): x`, `feat(audio): x` when `scopes=net ui`, `wip: x` with default types, a 101-character subject, `feat: x\nbody on line two`, a body with `Claude-Session: https://claude.ai/code/session_01Abc`, one with `see https://claude.ai/code/session_01Abc`, one with `claude-session: x` in lower case.
  - refuses a personal author email when `repo.requireNoreply=true`; accepts `1+someone@users.noreply.github.com`; ignores the email when the setting is unset.
  - `tools/repo conf mainline` prints `main` without a conf file and `master` with `mainline=master  # comment`.
- [ ] **Step 2: Run them to see them fail.** Run: `claude/repo/tests/run test_commit_msg.sh`. Expected: FAIL, `tools/repo` missing.
- [ ] **Step 3: Implement** `conf`, `subject-ok`, `commit-msg` in `kit/tools/repo`, and `kit/githooks/commit-msg` (one line: `exec "$(git rev-parse --show-toplevel)/tools/repo" commit-msg "$1"`). The subject pattern is built from `types` and `scopes` (empty scopes: `[a-z0-9][a-z0-9._/-]*`).
- [ ] **Step 4: Run the tests to see them pass**, and `shellcheck` every script. Expected: all PASS, no shellcheck output.

### Task 2: Push rules

**Files:**
- Modify: `claude/repo/kit/tools/repo` (add `pre-push`)
- Create: `claude/repo/kit/githooks/pre-push`
- Test: `claude/repo/tests/test_pre_push.sh`

**Interfaces:**
- Consumes: `conf`, `check_message` (Task 1).
- Produces: `tools/repo pre-push <remote> <url>`, reading git's pre-push lines (`<local ref> <local oid> <remote ref> <remote oid>`) on stdin; exit 1 with a reason to refuse. `.githooks/pre-push` runs it, then `exec tools/check` when that exists.

- [ ] **Step 1: Write the failing tests**, with a bare repository as `origin`:
  - refuses `main` → `refs/heads/main` when origin already has `main`; allows it when origin has no `main` (all-zero remote oid); allows `feat/x`; allows `refs/tags/v1.0.0`; refuses deleting `main`.
  - with `mainline=master`, the same rules on `master`; with `integration=dev`, `dev` is protected too.
  - `branching=direct` allows pushing `main`.
  - refuses a push whose new commits include a bad subject or a session link; checks only commits origin doesn't have.
- [ ] **Step 2: Run them to see them fail.** Run: `claude/repo/tests/run test_pre_push.sh`. Expected: FAIL.
- [ ] **Step 3: Implement** `pre-push`: new commits are `remote_oid..local_oid`, or `git rev-list <local_oid> --not --remotes=<remote>` when the remote oid is all zeros.
- [ ] **Step 4: Run the tests to see them pass**, and shellcheck. Expected: all PASS.

### Task 3: Versions

**Files:**
- Modify: `claude/repo/kit/tools/repo` (add `version`, `next`, and the version-file readers and writers)
- Test: `claude/repo/tests/test_version.sh`

**Interfaces:**
- Produces: `read_version <file>` and `write_version <file> <X.Y.Z>` for `Cargo.toml` (`[package]`, else `[workspace.package]`), `package.json` (first `"version"`), `pyproject.toml` (`[project]`, else `[tool.poetry]`), `project.godot` (`config/version`), `export_presets.cfg` (`application/file_version` and `application/product_version` as `X.Y.Z.0`; `application/short_version` and `application/version` as `X.Y.Z`; nothing else, such as `min_macos_version_*`), `VERSION` (the whole file). Matched by file name; any other name exits 1 with `tools/repo doesn't know how to read <file>`.
- Produces: `tools/repo version` prints the current version: the newest `v*` tag reachable from HEAD, else the first of `version_files`, else `0.0.0`. `tools/repo next` prints the next version, or prints nothing and exits 1 when no release is due.

- [ ] **Step 1: Write the failing tests:**
  - `read_version`/`write_version` round-trip each format, using real-world `export_presets.cfg` lines (`application/file_version="0.15.0.0"`, `application/short_version="0.15.0"`, `application/min_macos_version_arm64="11.00"` untouched) and a Cargo workspace whose member versions must not change.
  - `next` for each row of the table before and after 1.0, `BREAKING CHANGE:` in a body, subjects ending ` (#12)`, `0.0.0` plus one `fix` giving `0.1.0`, only `chore`/`docs` exiting 1, and commits before the newest tag ignored.
- [ ] **Step 2: Run them to see them fail.** Run: `claude/repo/tests/run test_version.sh`. Expected: FAIL.
- [ ] **Step 3: Implement.** Section-scoped edits use awk (track the current `[section]`, replace the first matching key within it) writing to a temp file. `next` reads `git log --format='%s%n%b%x1e'` since the tag.
- [ ] **Step 4: Run the tests to see them pass**, and shellcheck. Expected: all PASS.

### Task 4: Releases

**Files:**
- Modify: `claude/repo/kit/tools/repo` (add `release`, `publish`, `changelog_section <version>`)
- Test: `claude/repo/tests/test_release.sh`

**Interfaces:**
- Consumes: `conf`, `next`, `write_version`.
- Produces:
  - `tools/repo release [X.Y.Z]`: needs a clean tree on the mainline (and `release=kit`, `changelog=manual`). With `branching=feature` it first runs `git switch -c chore/release-X.Y.Z`. It moves `[Unreleased]`'s entries under `## [X.Y.Z] - $(date +%F)`, drops empty `### …` groups from the moved block, leaves an empty `## [Unreleased]`, updates or adds the link lines when `origin` is on GitHub (`[Unreleased]: <base>/compare/vX.Y.Z...HEAD`; `[X.Y.Z]: <base>/compare/vPREV...vX.Y.Z`, or `<base>/releases/tag/vX.Y.Z` for the first), writes every `version_files` entry, and commits `chore(release): X.Y.Z`. It prints the version.
  - `tools/repo publish`: on a clean mainline whose newest changelog release is `X.Y.Z` with no tag yet, `git tag -a vX.Y.Z -m X.Y.Z`, `git push origin vX.Y.Z`, then `gh release create vX.Y.Z --title X.Y.Z --notes-file <that section>` when `origin` is on GitHub and `gh` is signed in.
  - `changelog_section <version>`: prints that release's entries.
  - Remote normalisation: `git@github.com:o/r.git`, `https://github.com/o/r(.git)` and `https://www.github.com/o/r.git` all give `https://github.com/o/r`.
- [ ] **Step 1: Write the failing tests:**
  - feature mode: makes `chore/release-0.1.0`, moves the entries, keeps an empty `[Unreleased]`, adds both link lines for a GitHub origin, writes `Cargo.toml` and `VERSION`, and commits with the exact subject `chore(release): 0.1.0`.
  - a second release turns `[Unreleased]: …/compare/v0.1.0...HEAD` into `…/compare/v0.2.0...HEAD` and adds `[0.2.0]: …/compare/v0.1.0...v0.2.0`.
  - direct mode commits on `main`; `release=own` and `changelog=generated` refuse with a message naming the setting.
  - refuses, changing nothing (`git status --porcelain` empty, same HEAD): a dirty tree, being off the mainline, no `## [Unreleased]`, an `[Unreleased]` with no entries, and an explicit version not above the current one.
  - a CRLF CHANGELOG.md releases correctly.
  - `publish` tags `v0.1.0` and pushes it to a bare origin (no `gh` for a non-GitHub origin), and refuses when the tag exists.
- [ ] **Step 2: Run them to see them fail.** Run: `claude/repo/tests/run test_release.sh`. Expected: FAIL.
- [ ] **Step 3: Implement**, with all edits staged in temp files and moved into place only after every step succeeded.
- [ ] **Step 4: Run the tests to see them pass**, and shellcheck. Expected: all PASS.

### Task 5: Repository checks

**Files:**
- Modify: `claude/repo/kit/tools/repo` (add `check`)
- Test: `claude/repo/tests/test_check.sh`

**Interfaces:**
- Consumes: `conf`, `check_message`, `read_version`.
- Produces: `tools/repo check`, printing each problem and exiting 1 if there were any:
  - **versions:** every `version_files` entry has the same version; it equals the newest `## [X.Y.Z]` in CHANGELOG.md when there is one; no `v*` tag is newer than that heading.
  - **changelog** (`changelog=manual`, on a branch other than the mainline and `integration`): a change under `changelog_paths` (an entry ending in `/` is a folder prefix, else an exact path) needs `[Unreleased]` to differ from the base's.
  - **commits:** every commit from the base to HEAD passes `check_message`.
  - The base is `origin/$GITHUB_BASE_REF` when that's set, else `origin/<target>` or `<target>` (the target is `integration` or the mainline). Without a usable base (shallow, no remote), it prints `skipped: <rule> (no base to compare with)` and doesn't fail.
- [ ] **Step 1: Write the failing tests:** a change under `src/` without an entry fails, and passes once `[Unreleased]` has a line; a `docs/` change passes without one; `generated` skips the rule; disagreeing `Cargo.toml` and `VERSION` fail; a version not matching the newest heading fails; a bad subject on the branch fails; with `mainline=master` the same; a depth-1 clone and a detached HEAD with `GITHUB_BASE_REF=main` don't crash.
- [ ] **Step 2: Run them to see them fail.** Run: `claude/repo/tests/run test_check.sh`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the tests to see them pass**, and shellcheck. Expected: all PASS.

### Task 6: repo-kit and the stacks

**Files:**
- Create: `claude/repo/bin/repo-kit`; `claude/repo/stacks/{rust,python,node,go,godot,shell}/{stack.conf,check,ci.yml}`; `claude/repo/templates/check.sh` (the `tools/check` frame); `claude/repo/templates/editorconfig`, `claude/repo/templates/gitattributes`
- Test: `claude/repo/tests/test_repo_kit.sh`

**Interfaces:**
- Consumes: the kit (Tasks 1 to 5).
- Produces `bin/repo-kit <command> [options] [dir]` (dir defaults to the repository here):
  - `install --stack S [--visibility private|public] [--audience A] [--branching feature|direct] [--merge claude|owner] [--mainline B] [--integration B] [--changelog manual|generated] [--release kit|own] [--scopes "…"] [--version-files "…"] [--changelog-paths "…"]`: copies the kit (`tools/repo`, `.githooks/commit-msg`, `.githooks/pre-push`, and `.github/workflows/rules.yml` when public), writes `.github/repo.conf` (stack defaults overridden by options, `kit=` the kit's version), writes `tools/check` from `templates/check.sh` plus `stacks/S/check` when it doesn't exist, writes `.editorconfig` and `.gitattributes` when missing, and sets `core.hooksPath`, `repo.requireNoreply` and the no-reply `user.email`. With `REPO_KIT_OFFLINE=1`, nothing that needs `gh`.
  - `update`: replaces kit-owned files when `kit/VERSION` is above the repository's `kit=`, then bumps `kit=`; never touches `tools/check`, documents or other conf values.
  - `status`: one line per item, `have <path>`, `missing <path>`, `kit <repo> <plugin>`, `hooks <path or unset>`, `email noreply|personal|unset`, `session-links <count in history>`, `leftovers <file>:<line>` for `{{` markers or `TODO` in documents.
  - `license <spdx> <holder>`, `gitignore <Template>…`: write from GitHub's licence and gitignore APIs through `gh api`; the gitignore appends the stack's extra lines.
  - `noreply`: prints `<id>+<login>@users.noreply.github.com` from `gh api user`.
  - `github [--dry-run]`: applies the spec's section 10 settings for the `origin` repository, printing `applied <setting>` or `refused <setting>: <GitHub's message>` per setting; `--dry-run` prints the `gh api` calls instead.
- Each `stacks/S/stack.conf` holds `version_files`, `changelog_paths`, `gitignore` (GitHub template names), `gitignore_extra`, `ecosystem` (Dependabot's), `init` (the command that starts a project) and `lfs` patterns; `check` holds the `run <name> <command…>` lines from the spec's section 7 table; `ci.yml` the toolchain steps for `check.yml`.
- [ ] **Step 1: Write the failing tests:** `install --stack rust` in a fresh repository, offline, writes every file listed, the conf values (`version_files=Cargo.toml`), and the local git config; it doesn't overwrite an existing `tools/check`; it works in a folder named `my project`. `update` with a higher kit version replaces `tools/repo` and keeps a hand-edited `tools/check`; with an equal version it changes nothing. `status` reports a missing `SECURITY.md` for a public repository and a `{{name}}` leftover. `github --dry-run` prints the merge-settings call and, for public, the security calls.
- [ ] **Step 2: Run them to see them fail.** Run: `claude/repo/tests/run test_repo_kit.sh`. Expected: FAIL.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the tests to see them pass**, and shellcheck. Expected: all PASS.

### Task 7: Claude's guard

**Files:**
- Create: `claude/repo/hooks/hooks.json`, `claude/repo/hooks/git-guard`
- Test: `claude/repo/tests/test_guard.sh`

**Interfaces:**
- Consumes: `tools/repo subject-ok` and `tools/repo conf` from the repository being worked in.
- Produces: a `PreToolUse` hook on `Bash` reading `{tool_input.command, cwd}`; exit 2 with the reason on stderr to block, else exit 0. Without jq it allows everything.

- [ ] **Step 1: Write the failing tests** (feeding JSON on stdin):
  - in any folder: blocks `git commit -m "…Claude-Session: https://claude.ai/code/session_x"` and a `gh pr create --body` holding a session URL; allows `git status`.
  - in a repository with `repo.conf` (feature): blocks `git commit -m "feat: x"` on `main` once it has a commit; allows it on `feat/x` and in an empty repository; blocks `git commit -n …`, `git commit --no-verify …` and `git push --no-verify`; blocks `git push origin main` and a bare `git push` from `main`, unless `origin/main` doesn't exist; blocks `gh pr create --title "add a thing"` and allows `--title "feat: add a thing"`; checks `gh pr merge --subject` the same way.
  - in a repository without `repo.conf`: only session links are blocked.
- [ ] **Step 2: Run them to see them fail.** Run: `claude/repo/tests/run test_guard.sh`. Expected: FAIL.
- [ ] **Step 3: Implement.** Titles and subjects are read from `--title`/`-t`/`--subject` followed by a single- or double-quoted argument; anything it can't parse is left to the git hooks.
- [ ] **Step 4: Run the tests to see them pass**, and shellcheck. Expected: all PASS.

### Task 8: Templates

**Files:**
- Create in `claude/repo/templates/`: `README.md`, `CONTRIBUTING.md`, `CHANGELOG.md`, `CLAUDE.md`, `AGENTS.md`, `SECURITY.md`, `SUPPORT.md`, `CODE_OF_CONDUCT.md` (Contributor Covenant 2.1, verbatim from contributor-covenant.org, with `{{contact}}`), `pull_request_template.md`, `ISSUE_TEMPLATE/bug.yml`, `ISSUE_TEMPLATE/feature.yml`, `ISSUE_TEMPLATE/config.yml`, `CODEOWNERS`, `dependabot.yml`, `check.yml`
- Create: `claude/repo/kit/workflows/rules.yml`

**Interfaces:**
- Produces: skeletons with `{{name}}`-style markers that the skills fill, and a `<!-- … -->` note atop each saying what goes where and which `repo.conf` variant (feature or direct, claude or owner) a section depends on. `CONTRIBUTING.md` has these sections: setting up a clone, branches, commits (types and scopes table), changelog, versions (the table and the release steps), checks, pull requests, code, done means. `CLAUDE.md` starts with `@CONTRIBUTING.md`, then the spec's agent rules, then "The project". Both workflows use `actions/checkout` with `fetch-depth: 0`; `rules.yml`'s job is `rules`, `check.yml`'s is `check`.

- [ ] **Step 1: Write the templates.**
- [ ] **Step 2: Verify:** every YAML file parses (`uv run --no-project --with pyyaml python -c …`); `rules.yml` run against a sample PR title and body in a shell, with its script lines extracted, passes a good title and fails a bad one and a session link; CODE_OF_CONDUCT.md matches the official text apart from the contact.

### Task 9: The skills and the plugin manifest

**Files:**
- Create: `claude/repo/skills/new/SKILL.md`, `skills/adopt/SKILL.md`, `skills/work/SKILL.md`, `skills/release/SKILL.md`
- Modify: `claude/repo/.claude-plugin/plugin.json`, `claude/.claude-plugin/marketplace.json` (add `repo`, source `./repo`)

**Interfaces:**
- Consumes: `${CLAUDE_PLUGIN_ROOT}/bin/repo-kit`, the templates, the stacks, `tools/repo`.
- Produces: the four flows of the spec's section 11, as numbered steps that name exact commands; `work` describes the reviewer agent's brief (the branch's diff against the base, CONTRIBUTING.md and CLAUDE.md, none of the author's reasoning; findings most serious first) and says `/ship` and `/steward` aren't used in `merge=claude` repositories.

- [ ] **Step 1: Write the skills and manifest.**
- [ ] **Step 2: Verify:** `claude plugin validate ./claude` and `claude plugin validate ./claude/repo` pass; every path a skill names exists.

### Task 10: The dotfiles

**Files:**
- Modify: `shared/claude-settings.json` (`"attribution": {"sessionUrl": false}`), `shared/claude-plugins.txt` (`repo@dotfiles`), `README.md`, `CHANGELOG.md`, `home/claude/.claude/CLAUDE.md` (a "Repositories" section: `/repo:new`, `/repo:adopt`, `/repo:work`, `/repo:release`)

- [ ] **Step 1: Make the changes.**
- [ ] **Step 2: Apply them here** with the dotfiles' own steps (`claude_settings`, `claude_plugins`), and verify: `jq .attribution ~/.claude/settings.json` shows `sessionUrl: false`; `claude plugin list` shows `repo@dotfiles` enabled; a second run changes nothing.

### Task 11: End to end

- [ ] **Step 1:** `/repo:new`'s steps for a sample Rust tool in a scratch folder, stopping before GitHub: `tools/check` passes, `repo-kit status` shows nothing missing and no leftovers, and the first commit is `chore(repo): set up the repository` with no session link.
- [ ] **Step 2:** `repo-kit status` on copies of two existing repositories: the inventory `/repo:adopt` would show; the one that commits straight to `main` is recorded as `branching=direct`.
- [ ] **Step 3:** A headless `claude -p` session in the scratch repository asked to commit with a `Claude-Session:` trailer is blocked by the guard.
- [ ] **Step 4:** Ask the owner before trying the GitHub steps on a throwaway private repository; report the result either way.
- [ ] **Step 5:** All tests and shellcheck once more; then offer the commits.
