# How I work

## Before building

- When a request leaves real choices open (scope, behaviour, the look, the data), ask focused
  questions before writing code, several at once if that's what it takes, and say which
  assumptions you are making.
- For anything bigger than a small fix, agree on the design with me first, then build it.

## Commits

- Conventional commits: `feat(scope): …`, `fix: …`, `docs: …`, `test: …`, `refactor: …`,
  `chore: …`.

## Repositories

- New repositories go through `/repo:new`, and existing ones are brought in with `/repo:adopt`
  (the `repo` plugin).
- In a repository with a `.github/repo.conf`, every change follows `/repo:work`, and releases
  `/repo:release`.
- Never put a Claude session link in a commit, a pull request, an issue or a release: no
  `Claude-Session:` trailer and no `claude.ai/code/session` URL. `Co-Authored-By` is fine.

## GodotPrompter

- Before implementing any Godot system, invoke the matching `godot-prompter:*` skill: `godot-grill`
  for a new system with open decisions, the domain skill (`player-controller`, `multiplayer-sync`,
  `save-load`, ...) for a known change. Report the pattern you picked and the alternative you
  rejected.
- In a Godot project, load `godot:godot-workflow` first: it says how to set the project up, run the
  game silently (`godot-run`) and check it (`godot-check`) on this machine. A project's own
  `CLAUDE.md` rules on running and testing come first.

## Design

- UI mockups and front-end polish go through impeccable (the `impeccable` plugin).
- I prefer GNOME and libadwaita apps, such as Nautilus, over KDE and Qt ones.

## This machine

@~/.claude/machine.md

- Toolchains: mise for Node, Go, Java and the like, rustup for Rust, uv for Python.
- My dotfiles are in `~/dotfiles`, managed by its `dot` command
  (`dot install`, `dot update`, `dot uninstall`). The config files in `~` are links into it, so
  change them in the repo.
