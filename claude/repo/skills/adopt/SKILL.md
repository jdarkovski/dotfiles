---
name: adopt
description: Use when the owner asks to bring an existing repository onto the repo kit's rules, or to update its kit ("adopt this repo", "make this repository professional", "set this repo up properly", "update the repo kit", "/repo:adopt"). Takes an inventory of what the repository has and how it already works, agrees one list of changes with the owner, then adds the kit, the missing documents and the GitHub settings without overriding the repository's own conventions; run again later, it updates the kit's files.
---

# Adopting an existing repository

The kit comes in around what the repository already does. Its deliberate choices (working straight
on `main`, a `dev` branch, a generated changelog, its own release process) are recorded in
`.github/repo.conf` and kept, not overridden. Its history is never rewritten.

`<plugin>` is the plugin's root: this skill's base directory, two folders up. `repo-kit` means
`<plugin>/bin/repo-kit`, and the kit's copy of `tools/repo` is `<plugin>/kit/tools/repo`, for use
before the repository has its own. Run both by absolute path, from inside the repository.

## Already adopted: an update

When `.github/repo.conf` exists, this is an update.

1. `repo-kit status` prints `kit <the repository's> <the plugin's>`. When they're equal, report
   the status and stop.
2. With feature branching, make a branch `chore/repo-kit-<the plugin's version>` from the
   up-to-date mainline; with direct branching, stay on the mainline.
3. `repo-kit update` replaces the kit's own files (`tools/repo`, `.githooks/`, the rules workflow).
   It never touches the repository's own files.
4. `tools/check` passes. Commit `chore(repo): update the repo kit to <version>`, and finish as
   `/repo:work` does: with feature branching, the pull request, the review and the merge; with
   direct branching, a push.

## 1. The inventory

Read, without changing anything:

- `repo-kit status --visibility <visibility>`, the visibility from
  `gh repo view --json visibility --jq .visibility` (lowercased): the documents and kit files it
  has, its hooks, the email its commits use, commits holding session links, and unpushed commits
  that break the rules.
- How it works today:
  - **branching**: `git log --oneline -40` on the mainline. Subjects ending in `(#N)`, or merge
    commits, mean pull requests (`feature`); plain commits straight on the mainline mean `direct`.
  - **integration**: a `dev` or `develop` branch that the mainline takes at releases.
  - **changelog**: a CHANGELOG.md with an `[Unreleased]` section is hand-written (`manual`); a
    git-cliff or release-please configuration means `generated`.
  - **release**: a release tool or workflow of its own (release-please, cargo-release,
    goreleaser, semantic-release) means `release=own`.
  - **version files**: run `<plugin>/kit/tools/repo read-version <file>` on each candidate
    (`Cargo.toml`, `package.json`, `pyproject.toml`, `project.godot`, `export_presets.cfg`,
    `VERSION`) and keep those that answer. Godot's export presets count only when they carry
    versions.
  - **types and scopes**: from its commit-msg tooling when it has some, else from the subjects in
    `git log --format=%s`.
  - **changelog paths**: the folders whose changes a reader of the changelog would notice.
  - **its own tooling**: hooks (`core.hooksPath`, `.husky/`, `.pre-commit-config.yaml`), a
    `tools/check` of its own, CI workflows, and commit or version scripts the kit would make
    redundant. `repo-kit install` keeps a `.githooks/commit-msg` or `pre-push` of its own as
    `.githooks/<name>.local`, which the kit's hook runs after its own checks; hooks in another
    `core.hooksPath` or in `.git/hooks/` stop running, and install prints a `todo` line for each.
    The list says which of these the owner keeps (moved where they still run) and which go.
- The stack: the closest of `<plugin>/stacks/` (a Godot game is godot, a Cargo project rust, and
  so on; shell when none fits).

## 2. One list, one yes

Show the owner one list:

- **Added**: the missing documents and kit files.
- **Replaced**: kit files the repository has an older copy of.
- **Kept, as the repository's choice**: each convention above that differs from the kit's
  defaults, and how it goes into `repo.conf`.
- **Changed in its own files**: existing documents that lack a section the rules depend on
  (CONTRIBUTING.md's commits, changelog, versions and checks; CLAUDE.md's import of CONTRIBUTING.md
  and the agent's rules), written in that document's own voice; its own `tools/check`, which gets a
  `run repo tools/repo check` step; and tooling the kit makes redundant, for the owner to keep or
  remove.
- **On GitHub**: what `repo-kit github --dry-run` lists, applied after the merge.
- **Raised, not changed**:
  - `session-links <n>`: commits in its history hold session links. The history stays as it is
    unless the owner asks for it to be rewritten, which is theirs to decide: it changes every later
    commit and needs a force-push.
  - `unpushed-breaking <n>`: local commits that the new hooks would refuse to push. They can be
    pushed before the kit goes in, or reworded: the owner's call.

Take one yes, or the owner's edits to the list.

## 3. The changes

1. From an up-to-date mainline: with feature branching, a branch `chore/repo-setup`; with direct
   branching, the mainline itself.
2. `repo-kit install --stack <stack>`, with an option for each choice kept: `--branching`,
   `--integration`, `--merge`, `--changelog`, `--release`, `--version-files "<files>"`,
   `--changelog-paths "<paths>"`, `--types "<types>"`, `--scopes "<scopes>"`, `--audience` and
   `--visibility`. It keeps an existing `tools/check`, `.editorconfig` and `.gitattributes`.
3. The documents: the missing ones from the skeletons in `<plugin>/templates/`, as
   `../new/references/documents.md` says, and the agreed changes to the existing ones. An existing
   `.gitignore` gets the lines it lacks from `repo-kit gitignore --stack <stack>`.
4. `repo-kit status` prints no `leftovers` line, and no `missing` line but one for a file the
   repository goes without on purpose (a licence the owner declined, or a .gitignore that
   `repo-kit gitignore` had nothing for); and `tools/check` passes.
5. Commit `chore(repo): adopt the repo kit`. With feature branching, push the branch and finish as
   `/repo:work` does: the pull request, the review and the merge. With direct branching, push.
6. After the merge, apply the GitHub settings the owner agreed to:
   `repo-kit github --description "<description>"`. Report each `refused` line.
