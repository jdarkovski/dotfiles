# shared/toolchains.sh: the languages mise manages, and rust through rustup; with languages off,
# only sesh
# shellcheck shell=bash

toolchains_install() {
  if [[ -n $(mise ls --current --missing 2>/dev/null) ]]; then
    say "installing what mise manages: $(mise ls --current --missing 2>/dev/null | awk '{ print $1 }' | paste -sd' ' -)"
    mise install
  fi
  for_module programming/languages toolchains_rust
}

# toolchains_rust: rustup's stable toolchain, with rust-analyzer and the std sources it reads; fedora
# packages rustup-init, and on macos, where homebrew has none, it's rustup's own installer
toolchains_rust() {
  local rustup=${CARGO_HOME:-$HOME/.cargo}/bin/rustup installed c tmp
  local -a init=(rustup-init)
  if [[ ! -x $rustup ]]; then
    say "installing rust's stable toolchain"
    if [[ $(os_id) == macos ]]; then
      tmp=$(mktemp -d)
      if ! fetch https://sh.rustup.rs "$tmp/rustup-init.sh"; then
        rm -rf "$tmp"
        todo "rust didn't install, as rustup's installer didn't download: run dot install again"
        return 0
      fi
      init=(sh "$tmp/rustup-init.sh")
    fi
    RUSTUP_INIT_SKIP_PATH_CHECK=yes "${init[@]}" -y --no-modify-path --default-toolchain stable -c rust-analyzer -c rust-src
    installed_note tool rust
    if [[ -n ${tmp:-} ]]; then rm -rf "$tmp"; fi
    return
  fi
  if ! "$rustup" show active-toolchain >/dev/null 2>&1; then
    "$rustup" default stable
    installed_note tool rust
  fi
  installed=$("$rustup" component list --installed)
  for c in rust-analyzer rust-src; do
    grep -qE "^$c(-|$)" <<<"$installed" || "$rustup" component add "$c"
  done
}

toolchains_update() {
  mise upgrade || warn "mise couldn't upgrade the languages"
  module_on programming/languages || return 0
  "${CARGO_HOME:-$HOME/.cargo}/bin/rustup" update || warn "rustup couldn't update rust"
  uv_tools_update
}

# uv_tools_update: the programs you've installed with uv tool; one that came from a file that's gone since
# has nothing to be upgraded from, so it stays as it is, where uv would fail on it every time
uv_tools_update() {
  local dir receipt source
  local -a tools=()
  dir=$(uv tool dir 2>/dev/null) || return 0
  for receipt in "$dir"/*/uv-receipt.toml; do
    [[ -f $receipt ]] || continue
    source=$(sed -nE 's/^requirements = \[\{[^}]*(path|editable|directory) = "([^"]*)".*/\2/p' "$receipt")
    if [[ -n $source && ! -e $source ]]; then continue; fi
    receipt=${receipt%/*}
    tools+=("${receipt##*/}")
  done
  ((${#tools[@]})) || return 0
  uv tool upgrade "${tools[@]}" || warn "uv couldn't upgrade its tools"
}
