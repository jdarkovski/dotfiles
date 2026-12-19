# A window for updates: design

Date: 2026-12-19. Status: approved by the owner in conversation ("looks good"). It replaces the Ghostty
window in `2026-12-19-top-bar-updates-design.md`; the rest of that design stands.

## Intent

Update now opens a terminal, which is no place for someone who doesn't use one. A small window says what
is being updated, how far along it is, and how it ended. `dot update` in a terminal stays as it is.

## Goals

- Update now opens a GNOME window. It asks for the password once, if sudo wants one, and never saves it.
- The steps by plain names, the current one marked, "Step 3 of 15", and a count within Fedora's packages.
  Details holds everything `dot update` prints.
- Closing the window leaves the update running. The icon's menu says "Updating… 3 of 15", for an update
  in a terminal too, and brings the window back. A notification says how it ended.
- The end: up to date, with what's left to do; or updated with problems, naming them; or not finished, with
  the step it stopped at, Try again and Copy details.

## Non-goals

- `dot install`: it asks questions, and runs before the icon is there.
- A cancel button, as stopping within a package transaction can break the system; the time remaining, as
  it would be a guess; restarting the computer.
- macOS and Ubuntu Server.

## Anti-goals

- Success shown when any part failed. Every warning `dot update` prints counts as a problem.
- Waiting unseen for an answer: a password asked for while the window is closed sends a notification.
- The password in a file, an argument or the environment.

## Constraints

- sudo remembers a password by terminal. Without one it asks again for each subshell, as tried in a Fedora
  45 container, so the update runs in a hidden terminal, from Python's `pty`: `script` isn't installed.
- sudo takes the password from an askpass program, which gets it from the window over a socket in a folder
  only the user can open.
- `dot update` pulls and starts again as the new scripts, so progress can begin again from the top.
- The computer is kept from sleeping or logging out while it runs.

## Approaches

1. **A libadwaita window in GJS, beside the extension** (chosen). It outlives the lock screen, which turns
   extensions off, can be closed and brought back, and shares the code that reads the progress.
2. **All in the icon's menu.** It closes at a click elsewhere, and the lock screen would take it, and the
   update's output, away.
3. **zenity.** Ready-made, but one bar and one line: no steps, no details, no way to reopen it.

## Left to the builder

The names of the steps, the wording, and the spacing.
