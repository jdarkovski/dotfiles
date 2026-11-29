# The `repo` plugin: design

2026-11-29. Status: draft, waiting for the owner's approval.

## Why

The owner starts repositories often, and each one has solved the same problems again,
differently: one has feature branches, a hand-written changelog and versions computed from commits;
another has a `dev` branch, a generated changelog and GitHub Actions; a third works on `main` alone.
Some of these repositories go public.

Rules written down for Claude haven't been enough. Claude-session links have leaked into commits
despite a memory rule against them: over a hundred `Claude-Session:` trailers in one repository's
history. Claude Code adds them itself in Remote Control sessions, unless told not to.

So the owner wants one plugin that gives every new repository a full, professional setup, brings
existing repositories up to it, and keeps every repository on its rules mechanically, not by memory.

## What the owner decided

- **Changelog:** written by hand. Each branch adds its own entry under `## [Unreleased]`, for the
  people who use the product, not about the code. A check fails a branch that changes the product
  without one. The format is [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/).
- **Branches:** `main` always works. Every change is a short branch with a pull request. Claude
  reviews its own branch, then squash-merges it with a conventional-commit subject. It stops and
  asks only for the owner's calls.
- **CI:** every repository gets local git hooks and one check command. Public repositories also get a
  GitHub Actions workflow running the same command, as outside contributors don't run the hooks.
- **Scope:** new repositories, and existing ones through an adopt mode that keeps the choices a
  repository made on purpose.
- **The review before a merge:** one fresh reviewer agent, given only the branch's diff and the
  repository's rules. It's the one exception to the owner's no-subagents rule.
- **How it's built:** skills, plus a kit each repository carries, plus guards on Claude's side
  (approach B, below).
- **CLAUDE.md:** every repository gets one, with these rules, so any Claude session follows them
  with or without the plugin.
- **Full professional setup:** the repository's documents, community files, templates, checks and
  GitHub settings, not a minimal skeleton.

## Goals

1. `/repo:new` turns an idea into a working, pushed, configured repository in one sitting, with
   every document written for that project (no placeholder text).
2. `/repo:adopt` brings an existing repository up to the same rules, without undoing its deliberate
   choices.
3. `/repo:work` and `/repo:release` make the everyday flow (branch, commit, pull request, review,
   merge, release) the same in every repository.
4. No commit or pull request ever carries a session link, and no commit carries the owner's
   personal email address, enforced by machinery, not memory.
5. The rules travel with each repository: a clone works the same for a person or an agent without
   this plugin, on Linux and macOS.

## Non-goals

- Rewriting existing history. Session links already in a repository's history stay unless the owner
  asks, as rewriting published history is destructive. Adopt mode reports them.
- `PRODUCT.md` and `DESIGN.md`: the impeccable plugin owns those.
- Building and publishing release artefacts (binaries, crates, npm packages), and deploy pipelines.
  A later version can add them per stack.
- Labels, project boards, milestones and GitHub Discussions.
- Windows beyond Git Bash.

## Anti-goals

The plugin has failed, even if it technically works, if:

- a repository only works while the plugin is installed;
- a document holds filler, placeholder text or claims that aren't true of the project;
- it forces its defaults onto a repository that chose otherwise (`main`-only work, a generated
  changelog);
- it creates a repository, makes one public or changes an existing repository's settings on GitHub
  without the owner's yes;
- a check or hook can be passed by habitually bypassing it (`--no-verify` is never used).

## Constraints

- It lives in the dotfiles, as a second plugin in the local `dotfiles` marketplace,
  `~/dotfiles/claude/repo`, which Claude reads in place. `dot install` installs it.
- Everything the kit puts in a repository is bash, written for macOS's bash 3.2, with nothing beyond
  git, sed, awk and grep. No `sed -i`, no GNU-only flags, no jq. The GitHub steps also need `gh`.
- Commits are already signed (the global git config signs commits and tags with an SSH key). Nothing
  may turn that off.
- Commit trailers: `Co-Authored-By: Claude …` is allowed (the owner's memory says so). Session links
  never are.
- The owner's global git email is a personal address. Every repository the plugin touches sets its
  own `user.email` to the owner's GitHub no-reply address,
  `<id>+<login>@users.noreply.github.com`, from `gh api user`.
- Documents are in British English, in a plain, direct voice.
- No subagents, except the one reviewer before each merge (section 11).
- GitHub Free doesn't protect branches in private repositories. The GitHub steps try, and fall back
  to the local hooks when GitHub refuses.

## Approaches

Three ways were considered.

- **A. Skills only.** Instructions and document templates, and Claude writes each repository's files
  from them. Quick to build, but it relies on Claude following instructions, which is exactly what
  failed with session links, and repositories drift apart.
- **B. Skills, plus a kit in each repository, plus Claude-side guards. Chosen.** The rules are
  enforced by files each repository carries (git hooks, a check command, a release script, a config
  file), so they hold without the plugin and in CI. Claude Code's own settings and a hook stop
  mistakes before git sees them. It costs more to build, and kits in old repositories go stale;
  adopt mode refreshes them.
- **C. Off-the-shelf tools** (commitlint, lefthook, release-please or semantic-release). Mature, but
  they add Node tooling to every repository, Godot and Python ones included, and release-please
  writes the changelog from commits, against the owner's choice of hand-written entries.

## The design

### 1. Where things live

```
~/dotfiles/claude/repo/
  .claude-plugin/plugin.json
  skills/new/SKILL.md          /repo:new
  skills/adopt/SKILL.md        /repo:adopt
  skills/work/SKILL.md         /repo:work
  skills/release/SKILL.md      /repo:release
  hooks/hooks.json             the Claude-side guard (section 8)
  hooks/git-guard
  bin/repo-kit                 installs and updates the kit in a repository
  kit/                         what goes into repositories (sections 3 to 6)
  templates/                   the documents' skeletons (section 6)
  stacks/<stack>/              per-stack pieces (section 7)
  tests/                       the kit's tests
```

The dotfiles also change: `shared/claude-plugins.txt` gains `repo@dotfiles`, the marketplace lists
the plugin, and `shared/claude-settings.json` gains `"attribution": {"sessionUrl": false}`, which
stops Claude Code from asking for the link in the first place (it covers the `Claude-Session` trailer
on commits and the URL in pull request descriptions). README, CHANGELOG and the global CLAUDE.md
mention the plugin.

### 2. A repository's own choices: `.github/repo.conf`

One small file says how this repository works. The hooks and scripts read it; adopt mode writes the
repository's deliberate exceptions into it. It is `key=value` lines, parsed with grep and sed, never
sourced.

```
# .github/repo.conf: how this repository works. .githooks/ and tools/ read it.
kit=1
mainline=main            # the branch that always works, where releases are tagged
branching=feature        # feature: every change on a branch with a pull request
                         # direct: commits go straight to the mainline
integration=             # where branches merge, when not the mainline: dev, for a repository that
                         # merges dev into main to release
merge=claude             # claude: Claude reviews and squash-merges its branches; owner: the owner merges
changelog=manual         # manual: hand-written entries; generated: built from commits
release=kit              # kit: tools/repo release and publish; own: the repository's own process
changelog_paths=src/ assets/ Cargo.toml    # a branch touching these needs a changelog entry
audience=users           # who the changelog is written for: users, players, developers
version_files=Cargo.toml # where the version lives; tools/release updates each
types=feat fix perf refactor test docs build ci chore revert
scopes=                  # allowed commit scopes, space-separated; empty allows any
visibility=private
```

### 3. Commits: `.githooks/commit-msg`

`git config core.hooksPath .githooks` is set in every clone the plugin touches, and CONTRIBUTING.md
tells everyone else to set it. The hook runs `tools/repo commit-msg <file>`, which rejects:

- a subject that isn't `type(scope)!: subject`, with the types and scopes from `repo.conf`, or one
  longer than 100 characters. Git's own `Merge …`, `Revert "…"`, `fixup! …` and `squash! …` pass;
- a second line that isn't blank;
- a session link anywhere in the message: a `Claude-Session:` trailer, or a `claude.ai/code/session`
  URL (case-insensitive);
- an author email that isn't a GitHub no-reply address, in a clone where the local git setting
  `repo.requireNoreply` is true. `repo-kit` sets it in the owner's clones; it isn't committed, so an
  outside contributor using their own address isn't refused.

The message says what's wrong and what would pass.

### 4. Pushes: `.githooks/pre-push`

Runs `tools/repo pre-push`, then `tools/check`. `tools/repo pre-push`:

- refuses a push to the mainline (and to the `integration` branch, when there is one) when
  `branching=feature`, except creating it on a remote that doesn't have it yet (a new repository's
  first push), and tags;
- checks every commit being pushed that the remote doesn't have, by the commit-msg rules. Commits can
  arrive without the hook: made before adoption, or on GitHub's website.

### 5. Checks and releases: `tools/repo` and `tools/check`

Two scripts, with different owners:

- **`tools/repo`** is the kit's, and adopt mode replaces it when the kit moves on. Its subcommands:
  - `commit-msg <file>` and `pre-push`, for the hooks;
  - `check`: the repository rules. On a branch, a change under `changelog_paths` needs a changed
    `[Unreleased]` section (skipped with `changelog=generated`). The version files agree with each other and with the newest release in
    the changelog and the newest `v*` tag. The branch's commit subjects follow the rules;
  - `next`: prints the next version (below);
  - `release`: prepares a release (below);
  - `publish`: tags and publishes a merged release (below).
- **`tools/check`** is the repository's own: the kit writes it once, from the stack's template, and
  it's edited by hand from then on. It runs `tools/repo check`, then the stack's checks (formatting,
  lint, tests: section 7), and prints a PASS or FAIL line for each, exiting 1 if any failed.

**The next version** comes from the conventional subjects on the mainline since the newest `v*` tag
(squash-merging makes each one a pull request's title):

| Commits since the last release | Before 1.0 | From 1.0 on |
|---|---|---|
| any marked breaking (`!`, or a `BREAKING CHANGE:` footer) | minor | major |
| any `feat` | minor | minor |
| only `fix` or `perf` | patch | patch |
| none of those | no release | no release |

The first release is `0.1.0`.

**A release** (`/repo:release`):

1. From an up-to-date mainline, a branch named `chore/release-X.Y.Z`.
2. `tools/repo release` moves the `[Unreleased]` entries under `## [X.Y.Z] - YYYY-MM-DD`, opens a
   new empty `[Unreleased]`, updates the comparison links at the changelog's foot (when the remote is
   on GitHub), and writes the version into each of `version_files`. It knows `Cargo.toml` (the
   package's or the workspace's version), `package.json`, `pyproject.toml` (`[project]`),
   `project.godot` (`config/version`), Godot's `export_presets.cfg`, and a plain `VERSION` file.
   Anything else is an error that asks for support to be added.
3. The commit `chore(release): X.Y.Z`, a pull request, and the usual review and merge.
4. `tools/repo publish` on the merged mainline: a signed, annotated tag `vX.Y.Z`, pushed, and a
   GitHub release whose notes are that version's changelog section.

With `branching=direct`, steps 1 and 3 happen on the mainline. With `merge=owner`, Claude stops
once the pull request is open, and publishes after the owner has merged it. With `release=own`,
`release` and `publish` refuse and point to the repository's own process, which CONTRIBUTING.md
describes.

Commit subjects may end in a pull request's number, `(#N)`, as GitHub's squash commits do; the
100-character limit counts it.

### 6. The documents and files

The kit writes the machinery verbatim. Claude writes the documents from the skeletons in
`templates/`, filling them from what the owner says about the project and from the project itself,
never with placeholders.

| File | Every repository | Public only | Notes |
|---|---|---|---|
| `README.md` | ✓ | | What it is, its status, how to install and use it, where to go next. A CI badge when public |
| `CONTRIBUTING.md` | ✓ | | Setting up a clone, branches, commits (types and scopes table), changelog, versions and releases, checks, pull requests, the code's rules, what "done" means |
| `CHANGELOG.md` | ✓ | | Keep a Changelog's header and an empty `[Unreleased]` |
| `CLAUDE.md` | ✓ | | `@CONTRIBUTING.md`, so the rules live in one place, then the agent's own rules: no session links, `Co-Authored-By` allowed, never the personal email, never `--no-verify`, never commit or push to the mainline on a feature-branch repository, the review and merge flow, what to stop and ask about, `tools/check` before calling anything done. Then a short "the project" section kept current |
| `AGENTS.md` | ✓ | | For other agents: read CLAUDE.md and CONTRIBUTING.md |
| `LICENSE` | ✓ (asked) | | From GitHub's licence API, with the year and the holder the owner gives. A private repository can have none |
| `.editorconfig`, `.gitattributes`, `.gitignore` | ✓ | | `.gitignore` from GitHub's template for the stack, plus its build folders; LFS patterns where the stack has large binaries |
| `.github/repo.conf` | ✓ | | Section 2 |
| `.github/pull_request_template.md` | ✓ | | What and why, the `tools/check` output, the changelog line, and what the review found |
| `.githooks/`, `tools/repo`, `tools/check` | ✓ | | Sections 3 to 5 |
| `CODE_OF_CONDUCT.md` | | ✓ | Contributor Covenant 2.1, with the contact the owner gives |
| `SECURITY.md` | | ✓ | Supported versions, and reports through GitHub's private vulnerability reporting |
| `SUPPORT.md` | | ✓ | Where to ask a question, and where not to (security) |
| `.github/ISSUE_TEMPLATE/` | | ✓ | Bug and feature forms, and a `config.yml` that turns blank issues off and points security reports to the policy |
| `.github/CODEOWNERS` | | ✓ | The owner, so outside pull requests ask for their review |
| `.github/workflows/check.yml` | | ✓ | Section 9 |
| `.github/dependabot.yml` | | ✓ | GitHub Actions and the stack's package ecosystem, weekly |

### 7. Stacks

A stack supplies: how to start the project (its own tool: `cargo init`, `uv init`, `go mod init`, a
package manager, or `godot-project`), its `.gitignore` template, its version file, its
`changelog_paths`, its `tools/check` steps, and what CI must install. The first stacks:

| Stack | Checks in `tools/check` |
|---|---|
| Rust | `cargo fmt --check`, `cargo clippy --all-targets -- -D warnings`, `cargo test` |
| Python (uv) | `uv run ruff format --check`, `uv run ruff check`, `uv run pytest` |
| Node | the package manager's lint and test scripts |
| Go | `gofmt -l`, `go vet`, `go test ./...` |
| Godot | `godot-check` (from the godot plugin) |
| Shell or docs only | shellcheck on every script, and Markdown links |

Toolchains come the owner's way: rustup for Rust, uv for Python, mise for Node and Go. Another stack
gets a `tools/check` Claude writes for it, and its checks are added to the plugin later.

### 8. Claude's guard

A `PreToolUse` hook on Bash, in the plugin, reads each command before it runs.

- **Everywhere:** it blocks a `git commit`, `gh pr create`, `gh pr edit` or `gh pr merge` whose
  command text holds a session link, and says why.
- **In a repository with `.github/repo.conf`:** it blocks `--no-verify`; a commit or push on the
  mainline when `branching=feature`, unless the repository has no commits yet; and a `gh pr create`
  title or `gh pr merge` subject that isn't a conventional subject.

The guard gives early feedback. The git hooks are the enforcement, as they see the final message
however it was written.

### 9. CI, for public repositories

Two workflows, run on pull requests and on pushes to the mainline:

- `.github/workflows/rules.yml`, the kit's: the pull request's title is a conventional subject, and
  no commit or pull request body holds a session link. Its job is named `rules`.
- `.github/workflows/check.yml`, the repository's own: installs the stack's toolchain and runs
  `tools/check`. Its job is named `check`.

The mainline's protection requires both.

### 10. GitHub settings

After the owner's one yes (section 11), through `gh`:

- the description, topics and homepage;
- squash merging only, the squash commit's title and message from the pull request's title and body,
  head branches deleted after merging;
- a ruleset on the mainline: no deletion, no force-push, a linear history; with `branching=feature`,
  changes only through a pull request; on public repositories, the `rules` and `check` jobs
  required. On a private repository GitHub Free
  refuses it; the step says so, and the local hooks stand in;
- on public repositories: private vulnerability reporting, Dependabot alerts and security updates,
  and secret scanning's push protection.

### 11. The skills

**`/repo:new`**

1. One round of questions: the name and a one-line description; private or public; the stack; the
   licence (recommended by the kind of project: MIT for tools and libraries, AGPL-3.0 for servers,
   none for a closed game); for public repositories, the code of conduct's contact; who the changelog
   is for. The owner shown is the account `gh` is signed in as.
2. A folder (`~/projects/<name>` unless the owner says otherwise), `git init -b main`, the repository's
   no-reply `user.email` and `core.hooksPath`.
3. The stack's own start, then `repo-kit install`, then the documents.
4. `tools/check` passes. The first commit, `chore(repo): set up the repository`, goes on `main`.
5. A summary of what will happen on GitHub (the repository, its visibility, its settings), and one
   yes. Then the repository is created, `main` pushed and the settings applied. What GitHub refused
   is reported.

**`/repo:adopt`**

1. An inventory: which documents, kit files and settings exist, and which conventions the repository
   follows already (work straight on `main`, a `dev` branch, a generated changelog, existing hooks,
   CI). Session links already in its history are reported, not touched.
2. One list for the owner: what will be added, what kit files will be replaced, what stays as it is
   (recorded in `repo.conf` as the repository's choice), and the GitHub settings that would change.
   One yes, or edits to the list.
3. The changes on a branch `chore/repo-setup`, with a pull request, reviewed and merged as usual (or
   straight on the mainline for a `direct` repository). The GitHub settings after the merge.
4. Run again later, it updates kit files to the kit's current version and leaves the repository's own
   files alone.

**`/repo:work`**: the everyday flow, and the default whenever Claude changes a repository with a
`repo.conf`.

1. From an up-to-date mainline, a branch `type/short-name` (an issue number may lead the name:
   `fix/42-revive-desync`).
2. Small conventional commits. When the change reaches `changelog_paths`, an entry under
   `[Unreleased]` in the right group (Added, Changed, Deprecated, Removed, Fixed, Security), written
   for the repository's `audience`.
3. `tools/check` passes. A pull request whose title is the conventional subject the squash commit
   will carry, and whose body follows the template.
4. The review: one fresh reviewer agent gets the branch's diff against the mainline, the
   repository's CONTRIBUTING.md and CLAUDE.md, and nothing of the author's reasoning, and reports
   what's wrong, most serious first. Its findings are fixed test-first, `tools/check` runs again,
   and what it found and what was done goes in the pull request's body.
5. On a public repository, wait for CI to pass (`gh pr checks --watch`). Then squash-merge, delete
   the branch, update the mainline, and confirm `tools/check` passes there.
6. Stop and ask instead when the change needs the owner: a design or scope change, anything that
   breaks users, anything published or deployed, or a review finding that's a design question.
   With `merge=owner`, stop at step 4 and hand the pull request over.

`/ship` and `/steward` never merge, so in a `merge=claude` repository they aren't used for this
flow; CLAUDE.md says so. In a `merge=owner` repository, `/steward` can watch the pull request
afterwards.

**`/repo:release`**: section 5's release. Claude suggests a release when a milestone's work has
merged, and cuts one when the owner asks.

### 12. Keeping kits current

`repo.conf`'s `kit=N` records which kit version a repository has. `repo-kit update` replaces the
kit's own files (`tools/repo`, `.githooks/*`, `.github/workflows/rules.yml`) when the plugin's kit is
newer, and never touches files the repository owns (`tools/check`, the documents, `repo.conf`'s
values). `/repo:adopt` runs it.

### 13. How it's tested

- Every script passes shellcheck.
- `tests/` builds throwaway repositories in a temporary folder and runs the kit against them: messages
  the commit-msg hook must take and refuse; pushes the pre-push hook must allow and refuse; `next` for
  each row of the version table, before and after 1.0; `release` moving the changelog and writing each
  version-file format; `check` catching a missing changelog entry and disagreeing versions; and the
  session-link patterns.
- `/repo:new` end to end in a scratch folder, stopping before GitHub. The GitHub steps are tried on a
  throwaway private repository only with the owner's yes, and deleted afterwards on their word.
- `/repo:adopt` on copies of two existing repositories, checking it keeps one's `direct` work and
  adds nothing the other already has.

## Calls made in writing this up

Not decided by the owner; each is the designer's call, open to correction:

- The no-reply email check is switched on per clone, so outside contributors aren't refused.
- `integration` and `release=own` let adopt mode describe a repository with a `dev` branch and its
  own release process, instead of overriding it.
- The release commit is `chore(release): X.Y.Z` (the dotfiles' own form); the first release
  is `0.1.0`; a breaking change before 1.0 bumps the minor version.
- Subjects are limited to 100 characters, including a trailing `(#N)`; the mood isn't enforced, as the
  owner's subjects describe rather than command.
- New repositories go in `~/projects/<name>`.
- CI is two workflows, the kit's rules and the repository's checks, so updating the kit never touches
  a repository's own CI.
- A repository with no version file keeps its version in its tags and changelog alone.

## Left to the builder

- The skeletons' exact wording, within the constraints above.
- The guard's command parsing, the test harness's layout and the names of files inside the plugin.
- Per-stack details beyond the table in section 7.
