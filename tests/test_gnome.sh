# tests/test_gnome.sh: the top bar's updates: the check, the mark an update leaves, and the extension's words
# shellcheck shell=bash
# shellcheck disable=SC2016 # a stub's body is expanded when the stub runs
# shellcheck disable=SC2030,SC2031 # each case runs in a subshell of its own, on purpose
# shellcheck source=helpers.sh
source "$(dirname "$0")/helpers.sh"

rel=fedora/home/gnome/.local/bin/dotfiles-updates
state=$HOME/.cache/dotfiles-updates/state.json
get() { jq -r "$1" "$state"; }
commit() { git -C "$1" commit -q --allow-empty -m "$2"; }

# an upstream with a release, this machine's clone of it, two changes upstream and one here
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
git init -q -b main "$T/up"
mkdir -p "$T/up/$(dirname "$rel")" "$T/up/bin"
cp "$REPO/$rel" "$T/up/$rel"
printf '#!/bin/bash\necho "dot $*" >>"$T/calls"\nexit "${DOT_FAILS:-0}"\n' >"$T/up/bin/dot"
chmod +x "$T/up/bin/dot"
git -C "$T/up" add .
commit "$T/up" "feat: the start"
git -C "$T/up" tag v1.2.0
commit "$T/up" "feat: after the release"
git clone -q "$T/up" "$T/dots"
commit "$T/up" "feat: one"
commit "$T/up" 'fix: "two" \ three'
commit "$T/dots" "chore: mine"
# reached through a link, as stow leaves it
mkdir -p "$HOME/.local/bin"
ln -s "$T/dots/$rel" "$HOME/.local/bin/dotfiles-updates"
updates() { "$HOME/.local/bin/dotfiles-updates" "$@"; }

dnf_json='{"upgrades":[{"name":"mesa","arch":"i686","evr":"26.1-1"},{"name":"mesa","arch":"x86_64","evr":"26.1-1"},{"name":"sudo","arch":"x86_64","evr":"2:1.9-2"}]}'
online() {
  printf '%s\n' "$dnf_json" >"$T/dnf.json"
  stub dnf 'cat "$T/dnf.json"'
  stub flatpak 'printf "Spotify\tcom.spotify.Client\n\torg.gnome.Platform\n"'
}

# a check: the version, and what each of the three would bring
online
updates check
eq "version" 1.2.0 "$(get .version)"
eq "two commits are one update" 1 "$(get '.dotfiles.items | length')"
no "nothing for developers" grep -qE "feat:|chore:|unpushed|ahead" "$state"
eq "packages, once each" "mesa 26.1|sudo 1.9" "$(get '.packages.items | join("|")')"
eq "flatpaks, by name or else id" "Spotify|org.gnome.Platform" "$(get '.flatpaks.items | join("|")')"
eq "all checked" "true true true" "$(get '"\(.dotfiles.ok) \(.packages.ok) \(.flatpaks.ok)"')"
ok "with the time" test "$(get .packages.checked)" -gt 0
eq "the changelog, where it isn't on github" "file://$T/dots/CHANGELOG.md" "$(get .changelog)"
not_called "--refresh"
# a repo that can't be reached is a failure, where dnf would skip it and say nothing waits
called "skip_if_unavailable=0"
not_called "sudo"
called "flatpak remote-ls --user --updates"

updates check --refresh
called "--refresh"

# the changelog on github, however the remote is written
for url in https://github.com/you/dotfiles.git git@github.com:you/dotfiles.git ssh://git@github.com/you/dotfiles; do
  git -C "$T/dots" config remote.origin.url "$url"
  updates local
  eq "changelog for $url" https://github.com/you/dotfiles/blob/main/CHANGELOG.md "$(get .changelog)"
done
git -C "$T/dots" config remote.origin.url "$T/up"

# offline: the last result and its time stay, and it isn't called checked
jq '.dotfiles.checked = 5 | .packages.checked = 5 | .flatpaks.checked = 5' "$state" >"$T/old" && cp "$T/old" "$state"
stub dnf 'echo "no network" >&2; exit 1'
stub flatpak 'exit 1'
mv "$T/up" "$T/away"
updates check
eq "dotfiles offline" "false 5 1" "$(get '"\(.dotfiles.ok) \(.dotfiles.checked) \(.dotfiles.items | length)"')"
for s in packages flatpaks; do eq "$s offline" "false 5 2" "$(get "\"\(.$s.ok) \(.$s.checked) \(.$s.items | length)\"")"; done
mv "$T/away" "$T/up"

# a dnf that says it's fine and prints nonsense hasn't checked either
stub dnf 'echo "{ nonsense"'
updates check
eq "nonsense from dnf" "false 2" "$(get '"\(.packages.ok) \(.packages.items | length)"')"
# nothing waiting is an answer
stub dnf 'echo "{}"'
stub flatpak
updates check
eq "nothing waiting" "true 0 true 0" "$(get '"\(.packages.ok) \(.packages.items | length) \(.flatpaks.ok) \(.flatpaks.items | length)"')"

# local looks at git alone, and leaves the times be
jq '.dotfiles.checked = 5' "$state" >"$T/old" && cp "$T/old" "$state"
: >"$T/calls"
updates local
eq "local counts" "1 5" "$(get '"\(.dotfiles.items | length) \(.dotfiles.checked)"')"
git -C "$T/dots" reset -q --hard origin/main
updates local
eq "local after a pull" 0 "$(get '.dotfiles.items | length')"
eq "local asks no one else" "" "$(calls)"

# a state file cut short: started afresh
echo '{"version": "1' >"$state"
online
updates check
eq "after a broken state" "1.2.0 2" "$(get '"\(.version) \(.packages.items | length)"')"
eq "nothing left beside it" state.json "$(ls "$(dirname "$state")")"

# no release and no upstream: no version, and the dotfiles never checked
rm -f "$state"
git -C "$T/dots" tag -d v1.2.0 >/dev/null
git -C "$T/dots" config remote.origin.tagOpt --no-tags
git -C "$T/dots" branch -q --unset-upstream
updates check
eq "no version" "" "$(get .version)"
eq "no upstream" "false null 0" "$(get '"\(.dotfiles.ok) \(.dotfiles.checked) \(.dotfiles.items | length)"')"

no "an unknown word" updates nonsense 2>/dev/null

# the mark dot update leaves while it runs: its pid, gone when it ends, however it ends
cat >"$T/update.sh" <<EOF2
#!/usr/bin/env bash
set -euo pipefail
source "$REPO/lib.sh"
update_mark
if [[ \${1:-} == again ]]; then exec "\$0"; fi
cat "\$XDG_RUNTIME_DIR/dotfiles-update.pid" >"$T/seen"
echo "\$\$" >"$T/pid"
[[ -z \${STOP:-} ]] || die "stopped"
EOF2
chmod +x "$T/update.sh"
export XDG_RUNTIME_DIR=$T/run
mark=$XDG_RUNTIME_DIR/dotfiles-update.pid
mkdir -p "$XDG_RUNTIME_DIR"
"$T/update.sh"
eq "marked while it runs" "$(cat "$T/pid")" "$(cat "$T/seen")"
no "gone after" test -e "$mark"
"$T/update.sh" again
eq "marked after starting again" "$(cat "$T/pid")" "$(cat "$T/seen")"
no "gone after that" test -e "$mark"
STOP=1 "$T/update.sh" 2>/dev/null && fail "it stopped"
no "gone after an error" test -e "$mark"
# a second update leaves the first one's mark alone, and a killed one's is taken over
echo "$BASHPID" >"$mark"
"$T/update.sh"
eq "the first one's mark" "$BASHPID" "$(cat "$mark")"
echo 4194304 >"$mark"
"$T/update.sh"
eq "a dead one's" "$(cat "$T/pid")" "$(cat "$T/seen")"
no "gone after that too" test -e "$mark"
ok "update.sh leaves it" grep -qx update_mark "$REPO/update.sh"

# what it says as it goes, for the window and the icon: each step by name, and what went wrong
progress=$XDG_RUNTIME_DIR/dotfiles-update.progress
cat >"$T/steps.sh" <<EOF2
#!/usr/bin/env bash
set -euo pipefail
source "$REPO/lib.sh"
one() { :; }
two() { warn "two had trouble"; todo "restart two"; (progress skip); }
bad() { die "no good"; }
update_mark
progress step Dotfiles
if [[ \${1:-} == again ]]; then exec "\$0" "\${@:2}"; fi
UPDATE_STEPS=("one|The first" "\${1:-two}|The second")
run_steps "\${UPDATE_STEPS[@]}"
progress finished
EOF2
chmod +x "$T/steps.sh"
said() { tr '\t\n' ' |' <"$progress"; }
"$T/steps.sh" 2>/dev/null
eq "progress" "start |step Dotfiles|plan The first|plan The second|step The first|step The second|warn two had trouble|todo restart two|skip |finished |" "$(said)"
DOT_ASKPASS=/x "$T/steps.sh" bad 2>/dev/null && fail "bad stops it"
eq "an error, in the window" "start window|step Dotfiles|plan The first|plan The second|step The first|step The second|error no good|" "$(said)"
"$T/steps.sh" again 2>/dev/null
eq "started again" "start |step Dotfiles|start |step Dotfiles|" "$(said | cut -d'|' -f1-4)|"
echo "$BASHPID" >"$mark"
echo theirs >"$progress"
"$T/steps.sh" 2>/dev/null
eq "beside another update, not a word" "theirs|" "$(said)"
rm -f "$mark"

# an error of several lines is one line there, and a folder that's gone stops nothing
(
  lib
  PROGRESS=$T/p
  progress error $'these folders:\n  a\nmove them'
  eq "one line" "error these folders:   a move them|" "$(tr '\t\n' ' |' <"$T/p")"
  PROGRESS=$T/gone/p
  ok "no folder, no harm" progress step x
)

# the hidden terminal: a terminal for what runs in it, its output and exit status, and it carries on when
# nothing reads it any more, or when something is left behind in it
hidden=$REPO/fedora/home/gnome/.local/share/gnome-shell/extensions/dotfiles-updates@dotfiles/hidden-terminal.py
status=0
out=$("$hidden" bash -c '[[ -t 0 && -t 1 ]] && echo tty; exit 7' </dev/null) || status=$?
eq "a terminal, and the status" "tty 7" "${out%$'\r'} $status"
"$hidden" bash -c 'for i in {1..20000}; do echo "line $i of many"; done; echo whole >"$T/whole"' </dev/null | head -n 1 >/dev/null || true
eq "unread, it still ends" whole "$(timeout 20 bash -c 'until [[ -s $T/whole ]]; do sleep 0.2; done; cat "$T/whole"')"
SECONDS=0
"$hidden" bash -c 'setsid sleep 15 & echo left' </dev/null >/dev/null
ok "something left behind isn't waited for" test "$SECONDS" -lt 8

# the password: from the window's program when there is one, else from the terminal as ever
(
  lib
  : >"$T/calls"
  stub sudo '[[ $1 != -n ]] || exit 1; echo "askpass ${SUDO_ASKPASS:-none}" >>"$T/calls"'
  as_root true
  called "sudo true"
  keep_sudo
  called "sudo -v"
  not_called "askpass /"
  DOT_ASKPASS=/w/ask
  as_root true
  called "sudo -A true"
  called "askpass /w/ask"
  keep_sudo
  called "sudo -A -v"
)
unset XDG_RUNTIME_DIR
(
  lib
  update_mark
  no "no mark without a runtime folder" grep -q UPDATE_MARK <<<"$(trap -p EXIT)"
)

# uninstall turns the extension off, leaves the others on, and takes what stow leaves
(
  load fedora
  export DBUS_SESSION_BUS_ADDRESS=x
  dir=$HOME/.local/share/gnome-shell/extensions/dotfiles-updates@dotfiles
  mkdir -p "$dir"
  stub gsettings "[[ \$1 != get ]] || echo \"['a@b', 'dotfiles-updates@dotfiles', 'c@d']\""
  gnome_uninstall
  called "gsettings set org.gnome.shell enabled-extensions ['a@b', 'c@d']"
  no "the empty folder" test -e "$dir"
  no "the state" test -e "$(dirname "$state")"
  stub gsettings '[[ $1 != get ]] || echo "@as []"'
  : >"$T/calls"
  gnome_uninstall
  not_called "gsettings set"
)
ok "turned on by install" grep -qx "dotfiles-updates@dotfiles" <<<"$(lib && list "$REPO/fedora/extensions.txt")"

# the extension's words, where there's a gjs to run them
if command -v gjs >/dev/null; then gjs -m "$REPO/tests/gnome_state.js"; fi

# the app grid: folders take apps by category, but none that's in the dock or has its place by name elsewhere
(
  load fedora
  stub gsettings 'case "$*" in
  "get org.gnome.shell favorite-apps") echo "['"'"'steam.desktop'"'"']" ;;
  get*) echo "@as []" ;;
esac'
  : >"$T/calls"
  gnome_app_folders >/dev/null
  excluded=$(grep "/internet/ excluded-apps" "$T/calls" | grep " set ")
  for app in steam org.gnome.Settings org.neovim.nvim; do ok "$app stays out" grep -qF "'$app.desktop'" <<<"$excluded"; done
  no "its own app doesn't" grep -qF "'chromium-browser.desktop'" <<<"$excluded"
  called "/internet/ categories ['Network']"
  called "/internet/ apps ['chromium-browser.desktop', 'discord.desktop']"
)

# the file types: each once, to an app by its id, and the ones other apps claim to the right one
types=$REPO/fedora/home/gnome/.local/share/applications/mimeapps.list
eq "each type once" "" "$(grep "=" "$types" | cut -d= -f1 | sort | uniq -d)"
eq "every line whole" "" "$(grep -vE '^(#.*|\[Default Applications\]|[a-z-]+/[^ =]+=([^ ;=]+\.desktop;?)+)?$' "$types" || true)"
for t in application/json application/xml text/markdown text/vnd.trolltech.linguist text/plain; do
  ok "$t in neovim" grep -q "^$t=org.neovim.nvim.desktop;" "$types"
done
ok "web pages in firefox" grep -qx "text/html=org.mozilla.firefox.desktop" "$types"
ok "ogg in the audio player" grep -qx "audio/ogg=org.gnome.Decibels.desktop" "$types"

# the hidden drives: the rule goes in once, and out with uninstall
(
  load fedora
  DRIVE_RULES=$T/rules.d/90.rules
  stub udevadm
  stub findmnt 'exit 1'
  : >"$T/calls"
  gnome_drives >/dev/null
  called "install -D -m 644 $REPO/fedora/hidden-drives.rules $DRIVE_RULES"
  called "udevadm control --reload"
  mkdir -p "$T/rules.d"
  cp "$REPO/fedora/hidden-drives.rules" "$DRIVE_RULES"
  : >"$T/calls"
  gnome_drives
  not_called "udevadm"
  (unset DBUS_SESSION_BUS_ADDRESS; gnome_uninstall)
  called "rm -f $DRIVE_RULES"
)
