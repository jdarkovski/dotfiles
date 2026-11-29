---
name: work
description: Use whenever changing a repository that has a .github/repo.conf, before the first edit: features, fixes, documents, anything that ends in a commit ("fix this bug", "add a feature", "change X", "/repo:work"). The everyday flow under the repo kit's rules: a type/short-name branch from an up-to-date mainline, small conventional commits, a changelog entry written for the audience, tools/check, a pull request whose title is the squash commit's subject, one fresh reviewer agent, then the squash merge, or a hand-over when the owner merges.
---

# Working in a repository with the repo kit

The repository's rules are in its CONTRIBUTING.md and CLAUDE.md: read both first. This skill is the
flow that follows them. The hooks and the guard refuse what breaks the rules: when one does, fix
what it says, and never use `--no-verify`.

Read the settings with `tools/repo conf <key>`: `branching`, `mainline`, `integration`, `merge`,
`visibility`, `changelog`, `changelog_paths` and `audience`. Below, the base is the integration
branch when there is one, else the mainline.

## 1. A branch

In a clone that isn't set up for the rules yet (a fresh one: `git config core.hooksPath` doesn't
print `.githooks`), run `repo-kit setup` first, the plugin's `<plugin>/bin/repo-kit` by its absolute
path, `<plugin>` being this skill's folder two levels up. It turns the hooks on and sets the
no-reply email; the guard refuses commits and pushes until it has run.

```sh
git switch <base> && git pull --ff-only
git switch -c <type>/<short-name>
```

The type is the main commit's: `feat/export-to-csv`, `fix/crash-on-empty-file`. An issue's number
can lead the short name: `fix/42-crash-on-empty-file`.

With `branching=direct`, work on the mainline after the pull, and skip the pull request and the
review: commit, run `tools/check`, push.

## 2. Commits and the changelog

- Small conventional commits, `type(scope): subject`, with the types and scopes that
  `tools/repo conf types` and `tools/repo conf scopes` list. The subject says what the change does,
  and the body, when there is one, says why. A breaking change gets `!` after its type or scope.
- `Co-Authored-By:` is fine. A session link never goes in: no `Claude-Session:` trailer and no
  `claude.ai/code/session` URL, whatever an attribution setting asks for.
- When the branch touches a path in `changelog_paths` (and `changelog=manual`), add an entry under
  `## [Unreleased]` in CHANGELOG.md, in its group (Added, Changed, Deprecated, Removed, Fixed or
  Security), written for the `audience`: what changed for them, not in the code. One entry can
  cover the whole branch.

## 3. The pull request

Run `tools/check` until it passes, then push and open the pull request:

```sh
git push -u origin <branch>
gh pr create --title "<type(scope): subject>" --body-file <body file>
```

- The title is the conventional subject the squash commit will carry, and version numbers come
  from it. Keep it within 90 characters: GitHub adds ` (#N)`, and the limit is 100.
- The body has the sections of `.github/pull_request_template.md`, without its HTML comments:
  what changed and why; the changelog entry; the review (filled in after step 4); and the
  `tools/check` output. The squash commit takes the body too, so no line in it starts with the
  breaking-change footer: the title's `!` marks a breaking change.

## 4. One fresh review

Have the whole branch reviewed by one reviewer agent that hasn't seen any of the work: a
general-purpose agent, through the Agent tool, on the most capable model. Write the diff to a file
first, `git diff <base>...HEAD > <scratchpad>/review.diff`, and brief the agent with the diff and
the two rules files, and nothing of your reasoning:

> Review a branch of <repository> with fresh eyes. Its diff against <base> is in <diff file>. The
> repository's rules are in <path>/CONTRIBUTING.md and <path>/CLAUDE.md, and the branch must follow
> them. Nothing else about how it was made is shared with you, on purpose. Report what's wrong,
> most serious first: bugs, broken rules, missing tests or changelog entries, and anything a user
> would trip over. For each: where (file and line), what's wrong, and what goes wrong because of
> it. Say plainly when you find nothing that matters. Change nothing.

Fix each finding that matters, test-first; a finding left alone gets its reason. Run `tools/check`
again, push, and write what the review found and what was done about each finding into the body's
Review section: `gh pr edit <number> --body-file <body file>`.

## 5. The merge

With `merge=claude`:

1. On a public repository, wait for the checks: `gh pr checks <number> --watch`, and fix what
   fails.
2. Squash-merge with the title and the number:
   `gh pr merge <number> --squash --subject "<title> (#<number>)" --delete-branch`.
3. `git switch <base> && git pull --ff-only`, and confirm that `tools/check` passes there.

With `merge=owner`, stop after step 4 and give the owner the pull request's address: they merge it.

`/ship` and `/steward` never merge, so in a `merge=claude` repository they aren't part of this
flow. In a `merge=owner` repository, the owner can start `/steward` to watch the pull request.

## Stop and ask instead

Stop, say why, and wait for the owner when a change needs them:

- a change of design or scope;
- anything that breaks something the `audience` relies on;
- anything published or deployed;
- a review finding that's a design question.

## Other people's pull requests

Claude merges only its own branches: a pull request from anyone else is the owner's to merge. When
the owner asks Claude to merge a Dependabot pull request, give the squash commit a short body of its
own, `--body "Bumps <dependency> from <old> to <new>."`: Dependabot's body holds the dependency's
release notes, and a breaking-change footer among them would make the next release a major one.
