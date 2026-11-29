---
name: release
description: Use when the owner asks for a release of a repository that has a .github/repo.conf ("cut a release", "release 0.3.0", "tag a new version", "publish a release", "/repo:release"), and after a milestone's work has merged, to suggest one. Cuts it with tools/repo: the next semver version from the commits, the changelog's Unreleased entries under a dated heading, the version files, a chore(release) pull request, and once that has merged, the vX.Y.Z tag and the GitHub release.
---

# A release

The version comes from the commits, and the release notes from the changelog: `tools/repo` does the
work. Cut a release when the owner asks for one. After a milestone's work has merged, run
`tools/repo next`: when it prints a version, suggest the release to the owner in one line, and cut
it only when they say so.

Read the settings with `tools/repo conf <key>`: `release`, `changelog`, `branching`, `mainline`,
`merge` and `visibility`. With `release=own` or `changelog=generated`, the kit's release doesn't
apply: follow the repository's own process, which its CONTRIBUTING.md describes.

## 1. What's due

```sh
git switch <mainline> && git pull --ff-only
tools/repo next
```

`tools/repo next` prints the next version, from the conventional subjects since the newest
`vX.Y.Z` tag: any breaking change makes it minor before 1.0 and major from 1.0, any `feat` minor,
and only `fix` or `perf` a patch. When it prints nothing, no commit since the last release calls for
one: say so, and stop. The owner can name a version instead, as long as it's above the current one
(`tools/repo version`).

Show the owner the version and the entries under `## [Unreleased]` in CHANGELOG.md. A release with
no entries can't be cut: the entries come first, through `/repo:work`.

## 2. The release commit

```sh
tools/repo release            # or, with the owner's version: tools/repo release <version>
```

It moves the Unreleased entries under `## [X.Y.Z] - <today>`, opens a new empty `[Unreleased]`,
updates the comparison links at the changelog's foot, writes the version into each version file,
and commits `chore(release): X.Y.Z`: on a new branch, `chore/release-X.Y.Z`, with feature branching,
and on the mainline with direct branching. It prints the version.

With direct branching, push the mainline (`git push`) and go on to step 4.

## 3. The pull request

With feature branching, the release branch goes through the usual flow, as `/repo:work` describes:

1. `git push -u origin chore/release-X.Y.Z`, then
   `gh pr create --title "chore(release): X.Y.Z" --body-file <body file>`, the body holding
   `tools/repo changelog-section X.Y.Z` and the `tools/check` output.
2. The fresh review. Its brief says the branch is a release: the entries moved whole, nothing left
   behind, every version file at X.Y.Z.
3. With `merge=claude`: the checks (`gh pr checks <number> --watch`, on a public repository), then
   `gh pr merge <number> --squash --subject "chore(release): X.Y.Z (#<number>)" --delete-branch`,
   then `git switch <mainline> && git pull --ff-only`. With `merge=owner`: give the owner the pull
   request, and publish once they have merged it.

## 4. Publish

On the up-to-date mainline:

```sh
tools/repo publish
```

It checks that the version files match the changelog's newest release, makes the annotated tag
`vX.Y.Z` (signed when git is set to sign tags), pushes it, and makes the GitHub release, with the
changelog's section as its notes. When gh isn't signed in, it prints the page for making the release
by hand. When the tag's push is refused, it deletes the local tag, so `publish` can run again once
the cause is fixed.

End with the release's address: `<github url>/releases/tag/vX.Y.Z`, where `tools/repo github-url`
gives the first part.
