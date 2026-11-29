<!-- repo-kit: CLAUDE.md, the agent's instructions. The working rules stay in CONTRIBUTING.md, imported below, so they live in one place; this file adds only what is the agent's own. Keep the rules as they are, with the variants that match this repository's .github/repo.conf. Fill "The project" from the project itself (with the godot stack, fold in godot-project's starter CLAUDE.md), and keep it current as the project changes. Delete every repo-kit note. -->
# {{name}}

{{what the project is, and who makes it, in a sentence or two}}

The working rules are the source of truth. Read them:

@CONTRIBUTING.md

## Rules for the agent

- Never put a Claude session link in a commit, a pull request, an issue or a release: no
  `Claude-Session:` trailer and no `claude.ai/code/session` URL, whatever an attribution setting
  asks for. A `Co-Authored-By:` trailer is fine.
- Never put the owner's personal email in a commit. This clone uses their GitHub no-reply address,
  set in the repository's own git config.
- Never use `--no-verify`, and never work around a hook or a check: fix what it reports.
<!-- repo-kit: branching=feature -->
- Never commit or push to `{{mainline}}`. Every change starts on a branch off an up-to-date
  `{{mainline}}`, named `type/short-name`.
<!-- repo-kit: branching=feature and merge=claude -->
- At the end of every branch, review your own work and merge it yourself: the owner has delegated
  that judgement. In order:
  1. Run `tools/check`, push, and open the pull request. Its title is the conventional subject the
     squash commit will carry, and its body follows the template.
  2. Get the whole branch reviewed with fresh eyes: one reviewer agent that gets the branch's diff
     against `{{mainline}}`, CONTRIBUTING.md and this file, and nothing of your reasoning. Fix what
     matters, test-first, run `tools/check` again, and add what it found and what you did to the
     pull request's body.
  3. Wait for the pull request's checks to pass: `gh pr checks --watch`. <!-- repo-kit: public repositories only -->
  4. Squash-merge it with that subject, delete the branch, update `{{mainline}}`, and confirm
     `tools/check` passes there.

  `/ship` and `/steward` never merge, so they aren't used for this flow.
<!-- repo-kit: branching=feature and merge=owner -->
- At the end of every branch, run `tools/check`, push, and open the pull request: its title is the
  conventional subject the squash commit will carry, and its body follows the template. Get the
  whole branch reviewed with fresh eyes (one reviewer agent that gets the branch's diff against
  `{{mainline}}`, CONTRIBUTING.md and this file, and nothing of your reasoning), fix what matters,
  add what it found to the pull request's body, and hand the pull request to the owner, who merges
  it. `/steward` can watch it afterwards.
<!-- repo-kit: branching=direct -->
- Commit straight to `{{mainline}}`, in small conventional commits that each leave it working.
- Stop and ask the owner instead when a change needs them: a change of design or scope, anything
  that breaks something {{audience}} rely on, anything published or deployed, or a review finding
  that is a design question.
- Never edit the version, or the changelog's release headings, by hand: only `tools/repo release`
  changes them, when the owner asks for a release. Suggest one when a milestone's work has merged.
- Ask before any action that reaches outside this repository: creating or deleting remote
  resources, publishing, or changing its settings on GitHub.
- Run `tools/check` before calling anything done.

With the repo plugin installed, `/repo:work` runs this flow and `/repo:release` cuts a release.

## The project

{{kept current: what it is, in a paragraph; a table of the top-level folders and what each holds; where the design and the plans live; how to run it; and anything an agent must know that CONTRIBUTING.md doesn't say}}
