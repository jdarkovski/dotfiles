# Writing the documents

The skeletons are in `<plugin>/templates/`. Each starts with a note, `<!-- repo-kit: … -->` in
Markdown or `# repo-kit: …` in YAML and CODEOWNERS, saying what the file is for and how to fill it.
Write each document from its skeleton, then delete every note.

## Where each goes

| Skeleton | Goes to | In |
|---|---|---|
| `README.md` | `README.md` | every repository |
| `CONTRIBUTING.md` | `CONTRIBUTING.md` | every repository |
| `CHANGELOG.md` | `CHANGELOG.md` | every repository |
| `CLAUDE.md` | `CLAUDE.md` | every repository |
| `AGENTS.md` | `AGENTS.md` | every repository |
| `pull_request_template.md` | `.github/pull_request_template.md` | every repository |
| `CODE_OF_CONDUCT.md` | `CODE_OF_CONDUCT.md` | public ones |
| `SECURITY.md` | `SECURITY.md` | public ones |
| `SUPPORT.md` | `SUPPORT.md` | public ones |
| `ISSUE_TEMPLATE/bug.yml`, `feature.yml`, `config.yml` | `.github/ISSUE_TEMPLATE/` | public ones |
| `CODEOWNERS` | `.github/CODEOWNERS` | public ones |
| `dependabot.yml` | `.github/dependabot.yml` | public ones |
| `check.yml` | `.github/workflows/check.yml` | public ones |

`repo-kit` writes the rest: `LICENSE`, `.gitignore`, `.editorconfig`, `.gitattributes`,
`.github/repo.conf`, `.githooks/`, `tools/`, and `.github/workflows/rules.yml`.

## Markers

A marker is `{{…}}` (GitHub's own `${{ … }}` expressions in the workflows aren't markers: leave
them). A plain marker takes a value:

| Marker | Its value |
|---|---|
| `{{name}}` | the repository's name, as on GitHub |
| `{{title}}` | the name people see |
| `{{owner}}` | the GitHub account: `gh api user --jq .login` |
| `{{mainline}}`, `{{integration}}`, `{{audience}}` | `tools/repo conf <key>` |
| `{{contact}}` | the code of conduct's contact, as the owner gave it |
| `{{ecosystem}}` | `ecosystem=` in `<plugin>/stacks/<stack>/stack.conf` |
| `{{godot_version}}` | the part of `godot --version` before `.stable` (`4.7.1`, or `4.7` for a .0 release), which is how godot-builds names its releases |

A marker with a colon describes what to write, such as `{{what it is and who it's for, in a
sentence or two}}`: write that, from the project and from what the owner said. Where a marker
offers a choice for each setting (`branching=feature: …; branching=direct: …`), take the one
`.github/repo.conf` has.

Notes mark variants: a block after `<!-- repo-kit: branching=feature -->` belongs to feature-branch
repositories. Keep the blocks whose settings match `repo.conf` and the repository's visibility, and
delete the others along with every note.

## Rules

- No placeholder survives: no `{{`, no repo-kit note, no TODO. `repo-kit status` lists any it
  finds as `leftovers <file>:<line>`.
- Nothing untrue: a section with nothing true to say yet goes, rather than holding a promise.
  Describe what exists, not what's planned.
- British English, in plain words: short sentences, one rule to a bullet, no marketing. Say what to
  do, and why when it isn't obvious.
- Keep the skeletons' wording where it fits the project, and change it where it doesn't.

## File by file

- **CONTRIBUTING.md**: "You need" lists what `tools/check` needs; "It runs" says what the stack's
  checks do (read `tools/check`). The types table lists `tools/repo conf types`. "Code" holds the
  project's real conventions: ask the owner, or start from the stack's idioms they would recognise,
  and keep it short.
- **CLAUDE.md**: keep "Rules for the agent" as it is, with the variants for `repo.conf`. "The
  project" is the agent's map, kept current: what it is, a table of the top-level folders, where the
  design and the plans live, and how to run it. With the godot stack, fold in the starter CLAUDE.md
  that `godot-project` wrote: its rules join "Rules for the agent", and its game section becomes
  "The project".
- **CHANGELOG.md**: word for word, without the note.
- **README.md**: the badge only when public. "Getting started" gives the commands that really get
  it running.
- **check.yml**: the `{{toolchain steps…}}` line becomes the stack's
  `<plugin>/stacks/<stack>/ci.yml`, as it is, with its markers filled. The lfs note becomes
  `lfs: true` when `.gitattributes` has `filter=lfs`, and goes otherwise. With the godot stack,
  check that the Godot download answers: `curl -fsIL <its url> -o /dev/null`. The job stays named
  `check`: the mainline's ruleset requires it.
- **dependabot.yml**: the second entry takes the stack's ecosystem, and goes when the stack has
  none. When `repo.conf` lists scopes, add `deps` and `deps-dev` to them, as Dependabot's subjects
  use those.
- **SECURITY.md, SUPPORT.md**: how soon an answer comes is the owner's promise to make: write a
  week for security reports and a few days for questions, unless they say otherwise, and tell them
  what was written.
- **pull_request_template.md**: as it is, without the note. No line in it may start with the
  breaking-change footer, because the squash commit takes the pull request's body.
