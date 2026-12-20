# fedora/steps.sh: the order fedora's steps run in, for install, update and uninstall
# shellcheck shell=bash

os_install() {
  modules_first ask
  ask_questions
  keep_sudo
  open_apps_ask
  set_hostname
  system_install
  apps_install
  link_home
  shell_install
  git_install
  toolchains_install
  neovim_install
  for_module programming/vscodium vscodium_install
  for_module game-dev/godot godot_install
  for_module game-dev/unity unity_install
  for_module game-dev/unreal unreal_install
  for_module claude claude_install
  gnome_install
  for_module gaming/steam gaming_install
  for_module local-ai llm_install
  for_module rattle rattle_install
  open_apps_restart
  modules_settled
}

# what an update runs, with the name the update window gives each, and the module it belongs to, if any
UPDATE_STEPS=(
  "system_before_update|Safety snapshot"
  "system_update|Fedora packages"
  "apps_update|Apps"
  "link_home|Your settings"
  "shell_update|Command line"
  "toolchains_update|Programming tools"
  "neovim_update|Neovim"
  "vscodium_update|VSCodium|programming/vscodium"
  "unity_update|Unity|game-dev/unity"
  "claude_update|Claude Code|claude"
  "godot_update|Godot|game-dev/godot"
  "gnome_update|Desktop extensions"
  "gaming_update|Gaming|gaming/steam"
  "llm_update|Local AI|local-ai"
  "rattle_update|Rattle|rattle"
)

os_update() {
  modules_first
  keep_sudo
  open_apps_ask
  run_steps "${UPDATE_STEPS[@]}"
  open_apps_restart
}

os_uninstall() {
  say "removing the links"
  unlink_home
  gnome_uninstall
  gaming_uninstall
  apps_uninstall
  neovim_uninstall
  godot_uninstall
  unity_uninstall
}

# os_signins: what only you can sign in to, said last
os_signins() {
  local -a to=()
  if module_on claude; then to+=("Claude (claude)"); fi
  if module_on programming/languages; then to+=("Copilot (:Copilot auth in Neovim)"); fi
  if module_on social/spotify; then to+=("Spotify"); fi
  if module_on social/discord; then to+=("Vesktop"); fi
  if ((${#to[@]})); then todo "sign in to $(and_list "${to[@]}")"; fi
}

# os_uninstall_notes: what uninstall leaves behind, said once it's done
os_uninstall_notes() {
  cat <<'NOTES'

These stay, so remove them yourself if you want them gone:
  - the packages, Flatpaks and repos install added
  - GNOME's settings, extensions and dock
  - app data: Neovim's plugins, Claude Code's plugins and MCP servers (claude mcp remove takes
    blender_official away, as its launcher goes with the links, and claude plugin marketplace remove
    dotfiles takes the godot and repo plugins, which Claude reads from this repo), Claude's skill
    packs in ~/.local/share/claude-skills and their links in ~/.claude/skills, Blender's MCP add-ons
    and its online access, VSCodium's extensions
  - LM Studio and its launcher, in ~/.local/opt/lm-studio, and its models and engines in ~/.lmstudio
  - Godot, in ~/.local/bin/godot, and its launcher, icon and file type in ~/.local/share
  - the Unity CLI in ~/.local/bin (unity self-uninstall removes it), and Unity's editors and settings
  - Unreal Engine, in ~/.local/opt/UnrealEngine-<version>, and its launcher and file type in ~/.local/share
  - your git identity in ~/.config/git/local and your SSH key
NOTES
}
