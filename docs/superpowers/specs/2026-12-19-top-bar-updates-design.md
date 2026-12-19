# Updates in GNOME's top bar: design

Date: 2026-12-19. Status: approved by the owner in conversation ("sounds right, run with it").

## Intent

Nothing says when `dot update` is worth running, so it has to be remembered. An icon in GNOME's top bar
shows what is waiting and which version of the dotfiles this is, and starts the update.

## Goals

- An icon that is always there: plain when all is up to date, with a count when anything waits.
- Its menu: the version ("Dotfiles 1.2.0"); a row each for the dotfiles, Fedora's packages and the
  Flatpaks, the last two opening into their lists; Update now; Check again, with when the last check
  was; What's new, the changelog.
- It speaks to someone who uses the dotfiles. The owner, on seeing the first version: "the extension
  should be USER Facing not dev".
- Update now opens Ghostty running `dot update`, which stays open until it's closed. The button is off
  while an update runs, whoever started it.
- A check shortly after login, every four hours, and after each update. It needs no password.
- `dot install` links it and turns it on, `dot update` keeps it current, `dot uninstall` removes it.

## Non-goals

- macOS and Ubuntu Server.
- Counting what Neovim, Claude Code, the toolchains and the rest would update: they have no cheap check.
  Update now still updates them.
- Notifications: GNOME Software sends its own.

## Anti-goals

- Anything only a developer wants: commits, their messages, what isn't committed or pushed, Fedora's
  build numbers. The dotfiles' own update counts as one.
- Saying "up to date" when a check failed. A failed check keeps the last result and its time.
- Slowing or freezing GNOME Shell: every check runs in another process.

## Constraints

- `dot update` follows the upstream branch, not releases, so an update can arrive with the version
  unchanged. The version shown is the last release's.
- `dot update` updates only the user's Flatpaks, so only those are counted.
- GNOME 51 alone is declared, as it is the only one this was tried on. A GNOME that isn't listed leaves
  the extension off, so each new Fedora wants `shell-version` in `metadata.json` raised after a try.
- A new extension starts at the next login on Wayland.
- The repository is public and names no owner, so the uuid is `dotfiles-updates@dotfiles`.

## Approaches

1. **A script that checks and writes a state file, and an extension that only shows it** (chosen). The
   script is bash, like the rest, and is tested with the same stand-ins; the last result survives a
   lock, a logout and being offline.
2. **All of it in the extension.** One piece fewer, but the checks could only be tested inside a running
   GNOME Shell.
3. **A systemd timer for the checks.** Runs without the extension, which nothing needs, and adds units to
   enable, disable and clean up.

## Left to the builder

The icon, the spacing and the wording of the rows.
