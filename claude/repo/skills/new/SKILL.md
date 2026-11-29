---
name: new
description: Use when the owner asks to start a new repository or project ("make a new repo", "start a project called X", "set up a repository for this tool", "/repo:new"), before creating any folder. Sets it up the professional way in ~/projects/<name>: the stack's own start, the repo kit (hooks, tools/check, the rules), every document (README, CONTRIBUTING, CHANGELOG, CLAUDE.md, AGENTS.md, and for a public repository the code of conduct, security and support policies, issue forms and CI), a first commit on main, and, after one yes, the GitHub repository and its settings.
---

# A new repository

From its first commit, the repository has feature branches (unless the owner chooses otherwise),
conventional commits, a hand-written changelog, semver releases, the documents a professional
repository has, and never a Claude session link. Its hooks and `tools/check` hold those rules on
every machine, and the repo plugin's guard holds them for Claude.

`<plugin>` is the plugin's root: this skill's base directory, two folders up. `repo-kit` means
`<plugin>/bin/repo-kit`, run by its absolute path. Nothing goes to GitHub before the owner's yes in
step 6.

## 1. Ask, in one round

Find the owner's GitHub account first: `gh api user --jq .login`. When gh isn't signed in, ask the
owner to run `! gh auth login`. Then ask everything in one AskUserQuestion round, with a
recommendation for each:

- **Name and description**: the repository's name (lowercase, with hyphens: the folder and the
  GitHub repository), the title people see, and one line on what it is.
- **Visibility**: private, unless the owner wants it public. A public repository also gets the
  community files and CI.
- **Stack**: one of `<plugin>/stacks/`: rust, python, node, go, godot or shell.
- **Licence**: MIT for tools and libraries, AGPL-3.0 for servers, none for a closed game. A private
  repository can have none.
- **Code of conduct contact** (public only): an email address or a link, for reports.
- **Changelog audience**: users, players or developers.
- **Flow**, only when the owner might want a change: feature branches with Claude merging is the
  default; `--merge owner` has the owner merge; `--branching direct` commits straight to main.

## 2. The folder

Make `~/projects/<name>` (or wherever the owner says), and run `git init -b main` in it. An
existing folder with files in it is `/repo:adopt`'s job, not this one's. With the godot stack, load
the godot plugin's `godot:godot-workflow` skill first, when it's installed.

## 3. The stack's start, then the kit

Run each command in the new folder.

1. The stack's own start: `init=` in `<plugin>/stacks/<stack>/stack.conf`, with `{{owner}}`,
   `{{name}}` and `{{title}}` filled in. The shell stack has none.
2. `repo-kit install --stack <stack> --visibility <visibility> --audience <audience>`, plus the
   flow options the owner chose. It copies the kit in; writes `.github/repo.conf`, `tools/check`,
   `.editorconfig` and `.gitattributes` (with Git LFS for the godot stack's binaries); and sets this
   clone's `core.hooksPath`, `repo.requireNoreply` and no-reply `user.email`. Act on any `todo:`
   line it prints, or pass it on to the owner.
3. `repo-kit gitignore --stack <stack>`.
4. With a licence: `repo-kit license <SPDX id> "<holder>"`, the holder being the name the owner
   gives (else their GitHub login).
5. The version starts at 0.0.0, so that the first release is 0.1.0: for each file that
   `tools/repo conf version_files` lists, run `tools/repo write-version <file> 0.0.0`.

## 4. The documents

Write them from the skeletons in `<plugin>/templates/`, as `references/documents.md` says: which
files a repository gets, where each goes, how to fill the markers and the notes, and the voice. A
stack's start may have written its own README.md or CLAUDE.md: the skeleton replaces it, keeping
anything true it says (with the godot stack, the starter CLAUDE.md's rules and its game section).

Then run `repo-kit status`. It must print no `leftovers` line, and no `missing` line but one for a
file the repository goes without on purpose: LICENSE when the owner chose no licence, .gitignore
when `repo-kit gitignore` had nothing to add.

## 5. The first commit

Run `tools/check`, and fix what fails. Then commit everything on `main`:

```sh
git add -A
git commit -m "chore(repo): set up the repository"
```

In a feature-branch repository, it's the only commit made on `main`. When a hook refuses it, fix
what it says; never use `--no-verify`.

## 6. GitHub, after one yes

Show the owner, in one message:

- the repository: `<owner>/<name>`, private or public, its description, and topics (suggest a
  few: the stack and the kind of project);
- `main`, pushed;
- the settings, from `repo-kit github --dry-run --description "<description>" --topics "<topics>"`:
  squash merging only, the squash commit taking the pull request's title and body, branches
  deleted after merging, and the mainline's ruleset; on a public repository, private vulnerability
  reporting, Dependabot alerts and security updates, and secret scanning's push protection.

Ask for one yes. With it:

```sh
gh repo create <owner>/<name> --<visibility> --description "<description>" --source . --remote origin --push
repo-kit github --description "<description>" --topics "<topics>"
```

The push runs the pre-push hook, and with it `tools/check`. `repo-kit github` prints `applied` or
`refused` for each setting: report the refused ones. GitHub Free refuses a ruleset on a private
repository: say so, and that the hooks and the guard hold the rules locally.

End with the repository's address and what the owner can do next: `/repo:work` for the first
change.

## Additional resources

- **`references/documents.md`**: the documents, file by file: where each goes, its markers, and
  the voice.
