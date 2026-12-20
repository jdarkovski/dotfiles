# fedora/system.sh: rpm fusion, the coprs, vscodium's and unity hub's repos, codecs, packages and removals
# shellcheck shell=bash

system_install() {
  say "checking the system's repos and packages"
  system_repos
  system_codecs
  system_packages
  system_drivers
  system_removals
  system_snapshots
}

# system_before_update: a snapshot of /, where snapper is set up, so an update can be undone
system_before_update() {
  if [[ $(findmnt -no FSTYPE / 2>/dev/null) != btrfs ]] || ! as_root snapper -c root get-config >/dev/null 2>&1; then
    progress skip
    return 0
  fi
  say "taking a snapshot of / before the update"
  as_root snapper -c root create --description "before dot update" --cleanup-algorithm number ||
    warn "couldn't take a snapshot before the update"
}

system_update() {
  say "updating the system"
  # dnf leaves out a repo it can't reach and calls that a success
  dnf_query --refresh --setopt='*.skip_if_unavailable=0' makecache >/dev/null ||
    warn "some of the places Fedora's packages come from can't be reached, so their updates wait"
  as_root dnf upgrade -y --refresh
}

# dnf_query <args...>: a dnf that only looks, run as root so it reads the system's cache instead of
# downloading every repo's metadata into one of its own; -y takes the signing keys of the repos added
# here, and with no stdin it can't sit on a question its hidden output never shows
dnf_query() { as_root dnf -y "$@" </dev/null 2>/dev/null; }

# dnf_here <args...>: a dnf that only looks at what's installed, which needs neither root nor the repos
dnf_here() { dnf -y "$@" </dev/null 2>/dev/null; }

# system_snapshots: snapper for / on btrfs, for the snapshot each dot update takes first; no hourly
# ones, and the last 10 kept
system_snapshots() {
  [[ $(findmnt -no FSTYPE / 2>/dev/null) == btrfs ]] || return 0
  as_root snapper -c root get-config >/dev/null 2>&1 && return 0
  say "setting up snapshots of / with snapper"
  { as_root snapper -c root create-config / &&
    as_root snapper -c root set-config TIMELINE_CREATE=no NUMBER_LIMIT=10 NUMBER_LIMIT_IMPORTANT=10; } ||
    warn "couldn't set up snapper"
}

# rpm fusion (free and nonfree), fedora's openh264 repo, the coprs, and vscodium's and unity hub's repos
system_repos() {
  local fedora copr enabled
  fedora=$(rpm -E %fedora)
  if ! rpm -q --quiet rpmfusion-free-release rpmfusion-nonfree-release; then
    say "adding rpm fusion"
    as_root dnf install -y \
      "https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$fedora.noarch.rpm" \
      "https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$fedora.noarch.rpm"
  fi
  if ! grep -q '^fedora-cisco-openh264' <<<"$(dnf_query repolist --enabled)"; then
    say "turning on fedora's openh264 repo"
    as_root dnf config-manager setopt fedora-cisco-openh264.enabled=1
  fi
  enabled=$(dnf_query copr list || true)
  for copr in $(list "$DOTFILES/fedora/copr.txt"); do
    if ! grep -q "/$copr$" <<<"$enabled"; then
      say "adding the $copr copr"
      as_root dnf copr enable -y "$copr"
    fi
  done
  if module_on programming/vscodium && [[ ! -f /etc/yum.repos.d/vscodium.repo ]]; then
    say "adding vscodium's repo"
    as_root rpmkeys --import https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo/-/raw/master/pub.gpg
    as_root tee /etc/yum.repos.d/vscodium.repo >/dev/null <<'EOF'
[gitlab.com_paulcarroty_vscodium_repo]
name=download.vscodium.com
baseurl=https://download.vscodium.com/rpms/
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=https://gitlab.com/paulcarroty/vscodium-deb-rpm-repo/-/raw/master/pub.gpg
metadata_expire=1h
EOF
  fi
  local hub
  hub=$(cat <<'EOF'
[unityhub]
name=Unity Hub
baseurl=https://hub.unity3d.com/linux/repos/rpm/stable
enabled=1
gpgcheck=1
gpgkey=https://hub.unity3d.com/linux/repos/rpm/stable/repodata/repomd.xml.key
repo_gpgcheck=1
skip_if_unavailable=1
EOF
  )
  if module_on game-dev/unity && [[ $(cat /etc/yum.repos.d/unityhub.repo 2>/dev/null) != "$hub" ]]; then
    say "setting up unity hub's repo"
    printf '%s\n' "$hub" | as_root tee /etc/yum.repos.d/unityhub.repo >/dev/null
  fi
}

# rpm fusion's full ffmpeg in place of fedora's, then the multimedia group, as rpm fusion's guide does it
system_codecs() {
  if rpm -q --quiet ffmpeg-free; then
    say "swapping ffmpeg-free for rpm fusion's ffmpeg"
    as_root dnf swap -y ffmpeg-free ffmpeg --allowerasing
  elif rpm -q --quiet libavcodec-free; then
    say "swapping fedora's ffmpeg libraries for rpm fusion's"
    as_root dnf swap -y libavcodec-free ffmpeg-libs --allowerasing
  fi
  if ! rpm -q --quiet ffmpeg; then
    say "installing ffmpeg"
    as_root dnf install -y ffmpeg
  fi
  if ! grep -qE '^Installed[[:space:]]*: yes' <<<"$(dnf_query group info multimedia)"; then
    say "installing the multimedia codecs"
    as_root dnf install -y @multimedia --setopt=install_weak_deps=False --exclude=PackageKit-gstreamer-plugin
  fi
}

# the packages in packages.txt that aren't installed yet; the ones from vendors' own repos go in on
# their own, so a vendor's repo being down leaves a todo, not a failed install
system_packages() {
  local pkg
  local -a missing=() vendor=()
  for pkg in $(list "$DOTFILES/fedora/packages.txt"); do
    rpm -q --quiet "$pkg" && continue
    case $pkg in
      codium | unityhub) vendor+=("$pkg") ;;
      *) missing+=("$pkg") ;;
    esac
  done
  if ((${#missing[@]})); then
    say "installing ${#missing[@]} packages"
    as_root dnf install -y "${missing[@]}"
    installed_note rpm "${missing[@]}"
  fi
  for pkg in "${vendor[@]}"; do
    say "installing $pkg"
    if as_root dnf install -y "$pkg"; then
      installed_note rpm "$pkg"
    else
      todo "$pkg didn't install, as its repo may be down: run dot install again"
    fi
  done
  system_mark || warn "dnf couldn't mark the packages in the list as wanted"
}

# system_mark: a package in the list that was here already, as something else needed it, is wanted in its own
# right, or dnf would take it along once that other one goes
system_mark() {
  local came
  local -a mark
  came=$(dnf_here repoquery --installed --qf '%{name}\t%{reason}\n') || return 1
  mapfile -t mark < <(sed -n 's/\t.*Dependency$//p' <<<"$came" |
    grep -xF -f <(list "$DOTFILES/fedora/packages.txt") | sort -u || true)
  ((${#mark[@]})) || return 0
  as_root dnf mark -y user "${mark[@]}" >/dev/null
}

# rpm fusion's video drivers, 64 bit, and 32 bit too for steam and lutris; runs after the packages, as steam pulls in
# fedora's
system_drivers() {
  local -a decoding=(mesa-va-drivers-freeworld.x86_64)
  local games=""
  if module_on gaming/steam || module_on gaming/lutris; then games=1; fi
  if [[ -n $games ]]; then decoding+=(mesa-va-drivers-freeworld.i686); fi
  if ! rpm -q --quiet "${decoding[@]}"; then
    say "installing rpm fusion's video decoding drivers"
    as_root dnf install -y "${decoding[@]}"
  fi
  # the swap removes both of fedora's builds but brings back only the 64-bit one, so the 32-bit one follows
  if rpm -q --quiet mesa-vulkan-drivers; then
    say "swapping fedora's vulkan drivers for rpm fusion's"
    as_root dnf swap -y mesa-vulkan-drivers mesa-vulkan-drivers-freeworld
  fi
  if [[ -n $games ]] && ! rpm -q --quiet mesa-vulkan-drivers-freeworld.i686; then
    say "installing rpm fusion's 32-bit vulkan driver for steam"
    as_root dnf install -y mesa-vulkan-drivers-freeworld.i686
  fi
}

# the installed packages from remove.txt, except any that something you keep still needs
system_removals() {
  local -a wanted installed remove
  mapfile -t wanted < <(list "$DOTFILES/fedora/remove.txt")
  ((${#wanted[@]})) || return 0
  mapfile -t installed < <(rpm -qa --qf '%{NAME}\n' "${wanted[@]}" | sort -u)
  ((${#installed[@]})) || return 0
  mapfile -t remove < <(system_unneeded "${installed[@]}")
  ((${#remove[@]})) || return 0
  say "removing ${remove[*]}"
  as_root dnf remove -y "${remove[@]}"
}

# system_unneeded <package>...: the ones nothing that stays needs, one a line. dnf takes whatever needs a
# removed package with it, so a package is removed only while everything that needs it goes too; keeping one
# can keep another, so this repeats until nothing changes
system_unneeded() {
  local pkg needer all kept=1
  local -a remove=("$@") left
  while ((kept && ${#remove[@]})); do
    kept=0 left=()
    for pkg in "${remove[@]}"; do
      # with no answer it stays, as dnf would take what needs it along
      if all=$(dnf_query repoquery --installed --whatrequires "$pkg" --qf '%{name}\n'); then
        needer=$(grep -vxF -f <(printf '%s\n' "${remove[@]}") <<<"$all" | grep -m 1 . || true)
      else
        needer="something dnf couldn't name"
      fi
      if [[ -n $needer ]]; then
        warn "keeping $pkg: $needer needs it"
        kept=1
      else
        left+=("$pkg")
      fi
    done
    remove=("${left[@]}")
  done
  if ((${#remove[@]})); then printf '%s\n' "${remove[@]}"; fi
}
