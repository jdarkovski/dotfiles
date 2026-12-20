# Working on these dotfiles

- Commit straight to `main`, with conventional commits. No feature branches or pull requests here.
- `tests/run.sh` runs every test, and `tests/run.sh modules` one file. All of them pass before a commit.
- Every change people will notice gets an entry under `## [Unreleased]` in `CHANGELOG.md`, in the same piece of work.
- The files in `~` are links into this repo, so an edit here is live at once. Never run `dot install`, `dot update` or
  `dot modules on/off/set` to try something out: they change the computer. The tests use a home folder of their own.

## Releases

Release often: a finished feature or a batch of fixes is a release of its own, the same day. Don't wait to be asked, and
don't let work pile up under Unreleased. When a stage is done, its tests pass and it's been reviewed:

1. Pick the version from the commits since the last tag (`git describe --tags --abbrev=0`): a breaking change is a major,
   any `feat` a minor, and only fixes a patch. Breaking means someone has to do something by hand after `dot update`.
2. In `CHANGELOG.md`, move what's under Unreleased to `## [X.Y.Z] - <date>`, leave an empty Unreleased above it, and add
   the version's link at the foot.
3. Commit `chore(release): X.Y.Z`, and push `main`.
4. `git tag -a vX.Y.Z -m "vX.Y.Z"`, and push the tag.
5. `gh release create vX.Y.Z --title "vX.Y.Z" --notes-file <that section of the changelog>`.

Then say which version is out, with its link. Never move or reuse a tag that's been pushed.
