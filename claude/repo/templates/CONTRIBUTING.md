<!-- repo-kit: CONTRIBUTING.md, the repository's working rules, for people and agents alike. Plain sentences, one rule to a bullet, the sections in this order. Where a section has variants, each is marked with the .github/repo.conf setting it belongs to: keep the one this repository's repo.conf matches, and delete the others. Fill every {{marker}} from repo.conf and the project, and delete every repo-kit note. -->
# Working on {{title}}

How work happens in this repository. These rules apply to people and to AI agents alike. If a rule
here turns out to be wrong, change it {{branching=feature: "in a pull request"; branching=direct: "in a commit"}} rather than working around it.

## Setting up a clone

<!-- repo-kit: when .gitattributes keeps files in Git LFS, start with: "{{the kinds of file}} live in [Git LFS](https://git-lfs.com/). Install it, and run `git lfs install --skip-repo` once on the machine before cloning (or `git lfs pull` after)." -->

```sh
git config core.hooksPath .githooks
tools/check
```

You need {{what tools/check needs, with links: the stack's toolchain and anything else the project uses}}.

The hooks check every commit message, and run the checks before every push. Commits carry your
GitHub no-reply address rather than a personal email; GitHub shows yours under Settings, Emails:

```sh
git config user.email "<id>+<login>@users.noreply.github.com"
```

The owner's clones also set `git config repo.requireNoreply true`, which makes the hooks refuse to
push a commit with any other address.

## Branches

<!-- repo-kit: branching=feature, with no integration branch -->
- `{{mainline}}` always works. Nothing is committed to it directly.
- Every change happens on a short branch off an up-to-date `{{mainline}}`, named `type/short-name`
  after the kind of change: `feat/export-to-csv`, `fix/crash-on-empty-file`. An issue's number can
  lead the short name: `fix/42-crash-on-empty-file`.
- A branch reaches `{{mainline}}` through a pull request, squashed into one commit, and is then
  deleted.

<!-- repo-kit: branching=feature, with an integration branch -->
- `{{mainline}}` holds what was released, and `{{integration}}` what will be. Nothing is committed
  to either directly.
- Every change happens on a short branch off an up-to-date `{{integration}}`, named
  `type/short-name` after the kind of change: `feat/export-to-csv`, `fix/crash-on-empty-file`, and
  comes back to it through a pull request, squashed into one commit.
- {{how `{{integration}}` reaches `{{mainline}}` at a release}}

<!-- repo-kit: branching=direct -->
- Work happens on `{{mainline}}`, in small commits that each leave it working.
- A change that takes more than a sitting can go on a branch named `type/short-name`, and come back
  to `{{mainline}}` when it's done.

## Commits

Conventional commits: `type(scope): subject`.

<!-- repo-kit: the table lists the types in repo.conf; a repository that changed them lists its own. -->

| Type | Use it for |
|---|---|
| `feat` | something {{audience}} can see or do |
| `fix` | a bug {{audience}} could hit |
| `perf` | the same behaviour, faster |
| `refactor` | restructuring, with no change in behaviour |
| `test` | tests only |
| `docs` | documents only |
| `build` | the build, dependencies, vendored code |
| `ci` | GitHub's workflows |
| `chore` | housekeeping, and releases |
| `revert` | undoing an earlier commit |

{{the scope: with repo.conf's scopes empty, "The scope is optional, and names the part of the project the change is in: `cli`, `docs`."; with a list, "The scope is optional. When present it is one of: `a`, `b`, `c`."}}

- The subject says what the change does, in at most 100 characters, counting the ` (#N)` that a
  squash merge adds. The line after it is blank, and the body, when there is one, says why.
- A change that breaks something {{audience}} rely on has `!` after its type or scope:
  `feat(cli)!: rename the --out flag`. Its body ends with a line that starts `BREAKING CHANGE:` and
  says what breaks.
- No commit or pull request holds a Claude session link: no `Claude-Session:` trailer, and no
  `claude.ai/code/session` URL. A `Co-Authored-By:` trailer is fine.

The `commit-msg` hook refuses a message that breaks these rules, and says why. The types and scopes
live in `.github/repo.conf`: add one there when the project grows a new area.

## Changelog

<!-- repo-kit: changelog=manual -->
`CHANGELOG.md` follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

- Write the entry by hand, in the same branch as the change, under `## [Unreleased]`, in its group:
  Added, Changed, Deprecated, Removed, Fixed or Security.
- Write for {{audience}}: what changed for them, not what changed in the code.
- {{with changelog_paths in repo.conf: "A branch that touches `src/` or `assets/` must add an entry. The checks fail if it doesn't." (its paths, as a list); with none: "Add an entry whenever {{audience}} will notice the change."}}

<!-- repo-kit: changelog=generated -->
`CHANGELOG.md` is generated from the commit subjects {{when, and by what}}. Don't edit it by hand:
write the subject well instead, as it becomes the entry.

## Versions

<!-- repo-kit: release=kit -->
The version follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). It lives in
{{version_files from repo.conf, as a list: "`Cargo.toml`"; with none: "the release tags and the changelog alone"}}, and nobody edits it by hand. It changes only at a release, and the
new number comes from the commit subjects since the last one:

| Commits since the last release | Before 1.0 | From 1.0 on |
|---|---|---|
| any marked breaking | minor | major |
| any `feat` | minor | minor |
| only `fix` or `perf` | patch | patch |
| none of those | no release | no release |

The first release is `0.1.0`. {{what 1.0.0 will mean for this project, in a sentence}}

`tools/repo next` prints what the next version would be.

<!-- repo-kit: release=kit and branching=feature -->
To cut a release:

1. On an up-to-date `{{mainline}}`, run `tools/repo release`. It makes the branch
   `chore/release-X.Y.Z`, writes the new version, moves the Unreleased entries under a dated
   heading, and commits `chore(release): X.Y.Z`.
2. Push the branch, open its pull request with that title, and merge it once the checks pass.
3. On the updated `{{mainline}}`, run `tools/repo publish`. It tags the release `vX.Y.Z`, pushes the
   tag, and makes the GitHub release from the changelog's section.

<!-- repo-kit: release=kit and branching=direct -->
To cut a release:

1. On an up-to-date `{{mainline}}`, run `tools/repo release`. It writes the new version, moves the
   Unreleased entries under a dated heading, and commits `chore(release): X.Y.Z`.
2. Push it, then run `tools/repo publish`. It tags the release `vX.Y.Z`, pushes the tag, and makes
   the GitHub release from the changelog's section.

<!-- repo-kit: release=own -->
{{the repository's own release process: where the version lives, who cuts a release, and how}}

## Checks

One command runs everything, on your own machine:

```sh
tools/check
```

It runs {{what the stack's checks run, from tools/check: "formatting (cargo fmt), lint (clippy) and the tests"}}, and the repository's own rules: the
version files agree, a branch that needs a changelog entry has one, and every commit on the branch
is a conventional commit. The pre-push hook runs it before every push. Never bypass a hook with
`--no-verify`: fix what it reports.

<!-- repo-kit: visibility=public -->
On GitHub, every pull request runs two workflows, and both must pass before it can merge: `rules`
(its title is a conventional subject, and nothing in it holds a session link) and `check`
(`tools/check`, on a fresh machine).

## Pull requests

<!-- repo-kit: branching=feature -->
- One pull request per branch. Its title is a conventional subject, because the squash commit takes
  it, and version numbers are computed from it.
- The body follows the template: what changed and why, the changelog entry, what the review found,
  and the output of `tools/check`.
- Pull requests are squash-merged, and the branch is then deleted.

<!-- repo-kit: branching=feature and merge=claude -->
- Claude reviews its own branches and squash-merges them without waiting for the owner, who has
  delegated that judgement. The review is a fresh-eyes read of the whole branch, and what it found
  goes in the pull request's body. The owner can still review, comment on or revert anything
  afterwards.

<!-- repo-kit: branching=feature and merge=owner -->
- The owner reviews and merges every pull request.

<!-- repo-kit: visibility=public -->
- A pull request from outside is welcome. Open an issue first for anything big, so the change is
  agreed before the work starts. The owner reviews every one.

<!-- repo-kit: branching=direct, private: delete this section. branching=direct, public: "Changes from outside come as pull requests, which the owner reviews and merges." -->

## Code

{{the code's own rules, one bullet each, a bold lead then the reason: the conventions that matter here and that the checks don't already enforce}}
- **Comments say why**, not what.

## Done means

- `tools/check` passes.
- The changelog has its entry, when {{audience}} will notice the change.
- {{anything else "done" means here, one bullet each: "The change has been run, not only tested."}}
