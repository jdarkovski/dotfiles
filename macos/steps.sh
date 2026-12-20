# macos/steps.sh: the order macos's steps run in, for install, update and uninstall
# shellcheck shell=bash

os_install() {
  modules_first ask
  system_first
  ask_questions
  keep_sudo
  open_apps_ask
  set_hostname
  system_install
  apps_install
  link_home
  gui_env
  shell_install
  git_install
  toolchains_install
  neovim_install
  for_module programming/vscodium vscodium_install
  for_module game-dev/godot godot_install
  for_module game-dev/unity unity_install
  for_module game-dev/unreal unreal_install
  for_module claude claude_install
  desktop_install
  for_module look bar_install
  security_install
  for_module local-ai llm_install
  modules_settled
}

# macos's settings stay as you left them: desktop_install, bar_install and security_install are install's
# alone; a running bar only reads its config again
os_update() {
  modules_first
  keep_sudo
  open_apps_ask
  system_update
  apps_update
  link_home
  for_module look bar_update
  shell_update
  toolchains_update
  neovim_update
  for_module programming/vscodium vscodium_update
  for_module game-dev/unity unity_update
  for_module claude claude_update
  for_module game-dev/godot godot_update
  for_module local-ai llm_update
}

os_uninstall() {
  say "removing the links"
  unlink_home
  apps_uninstall
  bar_uninstall
  neovim_uninstall
  vscodium_uninstall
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
  - Homebrew, its formulae and casks, and Xcode
  - macOS's settings, the wallpaper and the Dock's apps, Touch ID for sudo (/etc/pam.d/sudo_local, and
    /usr/local/lib/pam/pam_reattach.so, which it names: remove sudo_local first) and the firewall
  - app data: Neovim's plugins, Claude Code's plugins and MCP servers (claude mcp remove takes
    blender_official away, as its launcher goes with the links, and claude plugin marketplace remove
    dotfiles takes the godot and repo plugins, which Claude reads from this repo), Claude's skill
    packs in ~/.local/share/claude-skills and their links in ~/.claude/skills, Blender's MCP add-ons
    and its online access, VSCodium's extensions
  - LM Studio's models and engines in ~/.lmstudio
  - the Unity CLI in ~/.unity (unity self-uninstall removes it), and Unity's editors and settings
  - Unreal Engine, which the Epic Games Launcher removes
  - your git identity in ~/.config/git/local and your SSH key
NOTES
}
