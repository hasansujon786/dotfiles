#!/usr/bin/env bash

# ------------------------------------------------
# -- Config paths --------------------------------
# ------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES="$(cd "$SCRIPT_DIR/.." && pwd)"
WINDOWS_STARTUP_DIR="$HOME/AppData/Roaming/Microsoft/Windows/Start Menu/Programs/Startup"
NVIM_CONFIG_DIR="$HOME/AppData/Local/nvim"
NVIM_PACKAGES_DIR="$HOME/AppData/Local/nvim-data/packages"

# ------------------------------------------------
# -- Global Variabss --------------------------------
# ------------------------------------------------
declare -A system_name
system_name[win]="Windows"
system_name[lin]="Linux"
system_name[mac]="MacOS"
system_name[Unknown]="Unknown"

GIT_EMAIL=""
GIT_NAME=""
HAS_SCOOP=false
OS="Unknown"
PACKAGE_MANAGER="none"

# ------------------------------------------------
# -- Utils fucntios ------------------------------
# ------------------------------------------------
set -euo pipefail # Exit immediately if a command fails
# Colored output for readability
info() { echo -e "\033[1;34m[INFO]\033[0m $*"; }
success() { echo -e "\033[1;32m[SUCCESS]\033[0m $*"; }
error() { echo -e "\033[1;31m[ERROR]\033[0m $*" >&2; }

if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
  error "Do not run this script as root/sudo. Run it as your normal user; it will use sudo when needed."
  exit 1
fi
# Output big title
heading() {
  echo " "
  figlet \ "$1"
}
compelteMessage() {
  echo ""
  heading "Done"
  success "Dotfiles setup finished for ${system_name[${OS}]}."
  info "Package manager: ${PACKAGE_MANAGER}"
  info "Dotfiles: $DOTFILES"
  info "Restart your terminal or session to apply all changes."
}
archive_config() {
  info "Backing up... $1"
  if [ -e "$1" ] || [ -L "$1" ]; then
    mv "$1" "$1.bak.$(date +%Y.%m.%d-%H.%M.%S)"
  fi
}
create_symlink() {
  info "Creating symlink: $1 -> $2"
  # $1 = symlink path (to)
  # $2 = actual path (from)
  if [[ "$OS" == "win" ]]; then
    local link target
    link="$(cygpath -w "$1")"
    target="$(cygpath -w "$2")"
    powershell New-Item -ItemType SymbolicLink -Path "'$link'" -Target "'$target'"
  else
    mkdir -p "$(dirname "$1")"
    ln -sfnT "$2" "$1"
  fi
}
set_path() {
  # Safely check if argument is provided using ${1:-}
  if [ -z "${1:-}" ]; then
    error "Missing argument. Usage: update_path_var <path-to-add>"
    return 1
  fi

  local NEW_PATH="$(cygpath -w "$1")"
  local SCRIPT="$(cygpath -w "$DOTFILES/scripts/set_path.ps1")"

  info "Updating PATH with: $NEW_PATH"

  powershell.exe -File "$SCRIPT" -newPath "$NEW_PATH"
  local status=$?

  if [ $status -ne 0 ]; then
    error "Failed to update PATH. PowerShell exited with status $status."
    return $status
  fi
}
set_var() {
  # Safely check if both arguments are provided
  if [ -z "${1:-}" ] || [ -z "${2:-}" ]; then
    error "Missing arguments. Usage: create_user_var <variable-name> <variable-value>"
    return 1
  fi

  local VAR_NAME="$1"
  local VAR_VALUE="$(cygpath -w "$2")"
  local SCRIPT="$(cygpath -w "$DOTFILES/scripts/set_var.ps1")"

  info "Creating user environment variable: $VAR_NAME=$VAR_VALUE"

  powershell.exe -File "$SCRIPT" -varName "$VAR_NAME" -varValue "$VAR_VALUE"
  local status=$?

  if [ $status -ne 0 ]; then
    error "Failed to create environment variable. PowerShell exited with status $status."
    return $status
  fi
}
map_pacman_pkg() {
  local pkg="${1#extras/}" # strip scoop bucket prefix
  case "$pkg" in
  charm-gum) echo "gum" ;;
  nodejs-lts) echo "nodejs npm" ;;
  gh) echo "github-cli" ;;
  delta) echo "git-delta" ;;
  tree-sitter) echo "tree-sitter-cli" ;;
  rust) echo "rust" ;;
  ntop) echo "btop" ;;
  mingw) echo "__skip__" ;;
  pwsh) echo "__skip__" ;;
  eget) echo "__skip__" ;;
  autohotkey) echo "__skip__" ;;
  kanata-cmd) echo "__skip__" ;;
  quicklook) echo "__skip__" ;;
  instant-eyedropper) echo "__skip__" ;;
  sublime-text) echo "__skip__" ;;
  antigravity-ide) echo "__skip__" ;;
  googlechrome) echo "__skip__" ;;
  zen-browser) echo "__skip__" ;;
  insomnia) echo "__skip__" ;;
  *) echo "$pkg" ;;
  esac
}

pacman_install() {
  local pacman_cmd=(pacman)
  if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    if command -v sudo &>/dev/null; then
      pacman_cmd=(sudo pacman)
    else
      error "pacman install requires root privileges (sudo not found)."
      return 1
    fi
  fi

  "${pacman_cmd[@]}" -S --needed --noconfirm "$@"
}

get() {
  for pkg in "$@"; do
    case "$PACKAGE_MANAGER" in
    scoop)
      info "Installing $pkg..."
      if scoop install "$pkg"; then
        success "$pkg installed successfully."
      else
        error "Failed to install $pkg."
        return 1
      fi
      ;;
    pacman)
      local name
      name="$(map_pacman_pkg "$pkg")"
      if [[ "$name" == "__skip__" ]]; then
        info "Skipping $pkg (not available via pacman)."
        continue
      fi

      info "Installing $name..."
      # shellcheck disable=SC2086
      if pacman_install $name; then
        success "$name installed successfully."
      else
        error "Failed to install $name."
        return 1
      fi
      ;;
    *)
      error "Unsupported package manager: $PACKAGE_MANAGER"
      return 1
      ;;
    esac
  done
}
is_installed() {
  # Returns 0 if the command is already on PATH, or 1 if missing.
  local cmd="$1"
  local label="${2:-$1}"

  if command -v "$cmd" &>/dev/null; then
    local version_info=""
    version_info=$("$cmd" --version 2>/dev/null || "$cmd" -v 2>/dev/null || true)
    version_info="${version_info%%$'\n'*}"

    if [[ -n "$version_info" ]]; then
      info "$label is already installed ($version_info)."
    else
      info "$label is already installed."
    fi
    return 0
  fi

  return 1
}
has_executable() {
  is_exe_installed() {
    exe="$1"
    powershell.exe -Command "
    \$found = Get-ItemProperty HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*,
                              HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\* |
              Where-Object { \$_.DisplayName -match '$exe' }
    if (\$found) { exit 0 } else { exit 1 }
  " >/dev/null 2>&1
  }

  if is_installed "$1"; then
    return 0 # true — executable found
  fi

  if [[ "$OS" == "win" ]] && is_exe_installed "$1"; then
    return 0 # true — executable found
  fi

  return 1 # false — not found
}
ensure_installed() {
  local pkg="$1"
  local exe="${2:-$1}"

  if has_executable "$exe"; then
    info "Found $exe. Skipping install."
  else
    get "$pkg"
  fi
}
ensure_scoop_bucket() {
  local bucket_name="${1:-}"

  if [ -z "$bucket_name" ]; then
    error "Missing argument. Usage: ensure_scoop_bucket <bucket-name>"
    return 1
  fi

  if scoop bucket list | awk '{print $1}' | grep -q "^$bucket_name$"; then
    info "Found Scoop bucket: '$bucket_name'"
  else
    info "Adding Scoop bucket: $bucket_name..."
    scoop bucket add "$bucket_name"
    local status=$?
    if [ $status -ne 0 ]; then
      error "Failed to add bucket: $bucket_name"
      return $status
    fi
  fi
}
ensure_yay() {
  if command -v yay &>/dev/null; then
    info "yay is already installed."
    return 0
  fi

  if [[ "$PACKAGE_MANAGER" != "pacman" ]]; then
    error "yay installation is only supported on pacman-based systems."
    return 1
  fi

  heading yay
  info "Installing yay from pacman repo..."
  pacman_install yay
}

detect_os() {
  case "$(uname -s)" in
  MINGW* | MSYS* | CYGWIN*)
    OS="win"
    PACKAGE_MANAGER="scoop"
    ;;
  Linux*)
    OS="lin"
    if command -v pacman &>/dev/null; then
      PACKAGE_MANAGER="pacman"
    else
      PACKAGE_MANAGER="none"
    fi
    ;;
  # Darwin*)
  #   OS="mac"
  #   PACKAGE_MANAGER="brew"
  #   ;;
  *)
    OS="Unknown"
    PACKAGE_MANAGER="none"
    ;;
  esac

  echo "      _       _         __ _ _"
  echo "   __| | ___ | |_      / _(_) | ___  ___"
  echo "  / _\` |/ _ \| __|____| |_| | |/ _ \/ __|"
  echo " | (_| | (_) | ||_____|  _| | |  __/\__ \\"
  echo "  \__,_|\___/ \__|    |_| |_|_|\___||___/"
  echo ""
  echo -e "  \033[1;34mSystem:\033[0m ${system_name[${OS}]} (${OS})"
  echo -e "  \033[1;34mPackage manager:\033[0m ${PACKAGE_MANAGER}"
  echo ""
}

ensure_bootstrap_tools() {
  if ! command -v figlet &>/dev/null; then
    get figlet
  fi

  if ! command -v gum &>/dev/null; then
    get charm-gum
  fi
}

setup_scoop() {
  if [[ "$PACKAGE_MANAGER" != 'scoop' ]]; then
    return
  fi

  # Check if Scoop is installed
  # Install scoop with powershell => Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force; iwr -useb get.scoop.sh | iex
  if ! command -v scoop &>/dev/null; then
    error "Scoop is not installed. Please install Scoop first."
    exit 1
  fi

  ensure_bootstrap_tools

  HAS_SCOOP=true
  ensure_scoop_bucket extras
}

setup_pacman() {
  if [[ "$PACKAGE_MANAGER" != 'pacman' ]]; then
    return
  fi

  if ! command -v pacman &>/dev/null; then
    error "pacman is not available. This Linux setup supports pacman-based systems only."
    exit 1
  fi

  ensure_bootstrap_tools
}

setup_package_manager() {
  case "$PACKAGE_MANAGER" in
  scoop) setup_scoop ;;
  pacman) setup_pacman ;;
  esac
}

trap 'error "Something went wrong. Exiting."' ERR
detect_os
setup_package_manager

# Exit if it isn't one of the supported system
if [[ "$OS" == 'Unknown' || "$PACKAGE_MANAGER" == 'none' ]]; then
  error "System $(uname -s) is not supported (supported Linux package manager: pacman)"
  exit 1
fi

# Exit if no dotfiles dir exists
if [ ! -d "$DOTFILES" ]; then
  error "Config directory $DOTFILES does not exist."
  exit 1
fi

setup_variables() {
  if [[ "$OS" == "win" ]]; then
    start ms-settings:developers
    mkdir -p ~/.config

    set_path "$DOTFILES/.bin"
    set_var ANDROID_HOME "$LOCALAPPDATA\Android\Sdk"
    set_var REPOES "D:/repoes"
  fi
}

# ------------------------------------------------
# -- Setup TUI & CLI Apps ------------------------
# ------------------------------------------------
setup_git() {
  declare -A conf_path
  conf_path[win]="$HOME/.gitconfig"
  conf_path[lin]="$HOME/.gitconfig"

  heading git
  if ! is_installed git; then
    get git
  fi

  if ! git config --global user.email >/dev/null 2>&1; then
    GIT_EMAIL=$(gum input --placeholder "Enter your email" --prompt "Email: ")
  fi

  if ! git config --global user.name >/dev/null 2>&1; then
    GIT_NAME=$(gum input --placeholder "Enter your name" --prompt "Name: ")
  fi

  if [ ! -z "$GIT_EMAIL" ]; then
    git config --global user.email "$GIT_EMAIL"
  fi

  if [ ! -z "$GIT_NAME" ]; then
    git config --global user.name "$GIT_NAME"
  fi

  git config --global init.defaultBranch main
  if [[ "$OS" == "win" ]]; then
    git config --global credential.helper manager
  fi
  git config --global alias.undo 'reset --soft HEAD^'
  git config --global alias.remove 'reset HEAD --'

  # archive_config "${conf_path[$OS]}"
  # create_symlink "${conf_path[$OS]}" "$DOTFILES/scripts/bash/.gitconfig"
}
setup_bash() {
  declare -A conf_path
  conf_path[win]="$HOME"
  conf_path[lin]="$HOME"
  bash_file_names=(".bashrc" ".inputrc" ".bash_profile")

  heading bash

  for file_name in "${bash_file_names[@]}"; do
    local source_file="$DOTFILES/scripts/bash/${file_name}"
    local symlink_file="${conf_path[$OS]}/${file_name}"

    if [[ -f "${source_file}" ]]; then
      archive_config "${symlink_file}"
      create_symlink "${symlink_file}" "${source_file}"
    fi
  done

}
setup_pwsh() {
  if [[ "$OS" == "win" ]]; then
    heading pwsh
    get pwsh

    # PowerShell resolves $PROFILE via the known Documents folder, which may be
    # redirected to OneDrive. $HOME/Documents is not reliable on Windows.
    local docs_dir
    docs_dir="$(powershell.exe -NoProfile -Command '[Environment]::GetFolderPath("MyDocuments")' | tr -d '\r')"

    local winps_dir_6_and_later="$docs_dir/PowerShell"
    archive_config "$winps_dir_6_and_later"
    create_symlink "$winps_dir_6_and_later" "$DOTFILES/PowerShell"

    # Windows PowerShell 5.1 (powershell.exe) uses a different profile directory
    # than pwsh, so link the same profile there as well.
    local winps_dir_5="$docs_dir/WindowsPowerShell"
    local profile="Microsoft.PowerShell_profile.ps1"
    mkdir -p "$(cygpath -u "$winps_dir_5")"
    archive_config "$winps_dir_5/$profile"
    create_symlink "$winps_dir_5/$profile" "$DOTFILES/PowerShell/$profile"
  fi

}
setup_nvim() {
  declare -A conf_path
  conf_path[win]="$HOME/AppData/Local/nvim"
  conf_path[lin]="$HOME/.config/nvim"

  heading nvim
  get neovim

  archive_config "${conf_path[$OS]}"
  create_symlink "${conf_path[$OS]}" "$DOTFILES/nvim"
}
setup_lazygit() {
  declare -A conf_path
  conf_path[win]="$HOME/AppData/Local/lazygit"
  conf_path[lin]="$HOME/.config/lazygit"

  heading lazygit
  get lazygit

  archive_config "${conf_path[$OS]}"
  create_symlink "${conf_path[$OS]}" "$DOTFILES/tui/lazygit"
}
setup_yazi() {
  declare -A conf_path
  conf_path[win]="$HOME/AppData/Roaming/yazi"
  conf_path[lin]="$HOME/.config/yazi"

  heading yazi
  get yazi

  if [[ "$OS" == "win" ]]; then
    mkdir -p "${conf_path[$OS]}"
    archive_config "${conf_path[$OS]}/config"
    create_symlink "${conf_path[$OS]}/config" "$DOTFILES/tui/yazi"
  else
    archive_config "${conf_path[$OS]}"
    create_symlink "${conf_path[$OS]}" "$DOTFILES/tui/yazi"
  fi
}
setup_opencode() {
  declare -A conf_path
  conf_path[win]="$HOME/.config/opencode"
  conf_path[lin]="$HOME/.config/opencode"

  heading opencode
  if [[ "$OS" == "win" ]]; then
    get opencode
  elif [[ "$OS" == "lin" ]]; then
    info "Skipping opencode package install on Arch (install manually if not using an AUR helper)."
  fi

  mkdir -p "${conf_path[$OS]}/themes"

  archive_config "${conf_path[$OS]}/themes"
  archive_config "${conf_path[$OS]}/tui.json"

  create_symlink "${conf_path[$OS]}/themes" "$DOTFILES/tui/opencode/themes"
  create_symlink "${conf_path[$OS]}/tui.json" "$DOTFILES/tui/opencode/tui.json"
}
setup_ytm() {
  if [[ "$OS" != "win" ]]; then
    return
  fi

  declare -A conf_path
  conf_path[win]="$HOME/AppData/Roaming/ytm-player"

  heading ytm

  archive_config "${conf_path[$OS]}/keymap.toml"
  archive_config "${conf_path[$OS]}/config.toml"

  mkdir -p "${conf_path[$OS]}"
  create_symlink "${conf_path[$OS]}/keymap.toml" "$DOTFILES/tui/ytm-player/keymap.toml"
  create_symlink "${conf_path[$OS]}/config.toml" "$DOTFILES/tui/ytm-player/config.toml"
}
setup_autohotkey() {
  if [[ "$OS" != "win" ]]; then
    return
  fi

  heading autohotkey
  get extras/autohotkey

  local symlink_path="$WINDOWS_STARTUP_DIR/main.ahk"
  rm -rf "$symlink_path"
  create_symlink "$symlink_path" "$DOTFILES/scripts/ahk/main.ahk"

  if [[ -e "$symlink_path" ]]; then
    explorer.exe "$(cygpath -w "$symlink_path")" || true
  else
    info "Skipping Explorer: $symlink_path does not exist"
  fi
}
setup_keymapper() {
  if [[ "$OS" != "lin" ]]; then
    return
  fi

  heading keymapper
  ensure_yay

  info "Installing keymapperd..."
  yay -S --needed --noconfirm keymapperd

  archive_config "$HOME/.config/keymapper"
  create_symlink "$HOME/.config/keymapper" "$DOTFILES/scripts/keymapper/"

  archive_config "$HOME/.config/systemd/user/keymapper.service"
  create_symlink "$HOME/.config/systemd/user/keymapper.service" "$DOTFILES/scripts/keymapper/keymapper.service"

  bash "$DOTFILES/scripts/keymapper/setup.sh"

  systemctl --user daemon-reload
  systemctl --user enable --now keymapper.service
}
setup_neru() {
  declare -A conf_path
  conf_path[win]="$HOME/AppData/Roaming/neru"
  conf_path[lin]="$HOME/.config/neru"

  heading neru

  # https://github.com/y3owk1n/neru
  local neru_bin=""
  if [[ "$OS" == "win" ]]; then
    neru_bin="$HOME/AppData/Local/Programs/neru/neru.exe"
  else
    neru_bin="$HOME/.local/bin/neru"
  fi

  if has_executable neru || [[ -x "$neru_bin" ]]; then
    info "Found neru. Skipping install."
  elif [[ "$OS" == "win" ]]; then
    info "Installing neru..."
    NERU_YES=1 powershell.exe -NoProfile -Command \
      "irm https://raw.githubusercontent.com/y3owk1n/neru/main/scripts/install.ps1 | iex"
  else
    info "Installing neru..."
    curl -fsSL https://raw.githubusercontent.com/y3owk1n/neru/main/scripts/install.sh | bash -s -- -y
  fi

  archive_config "${conf_path[$OS]}"
  create_symlink "${conf_path[$OS]}" "$DOTFILES/gui/neru"
}
install_various_cli_apps() {
  heading "Usefull CLI Apps"
  get wget curl fd ripgrep zoxide fzf delta jq eza bat bc qrencode gh

  if [[ "$OS" == "win" ]]; then
    get mingw make tree-sitter

    # htop-like system-monitor # btop
    get ntop
  fi

  if [[ "$OS" == "lin" ]]; then
    get base-devel make tree-sitter-cli wl-clipboard

    # htop-like system-monitor
    get btop
  fi

  # Easily install prebuilt binaries from GitHub. Ex: eget junegunn/fzf
  get eget

  # Git repository summary on terminal
  get onefetch tokei

  # Cast and control your Android device => https://github.com/Genymobile/scrcpy
  # check QtScrcpy a gui for scrcpy
  get scrcpy

  # Some extra tools
  # ensure_installed tldr tldr
  # ensure_installed fastfetch fastfetch
}

# ------------------------------------------------
# -- Setup GUI Apps ------------------------------
# ------------------------------------------------
setup_wezterm() {
  declare -A conf_path
  conf_path[win]="$HOME/.config/wezterm"
  conf_path[lin]="$HOME/.config/wezterm"

  heading wezterm
  if [[ "$OS" == "win" ]]; then
    get extras/wezterm
  elif [[ "$OS" == "lin" ]]; then
    get wezterm
  fi

  archive_config "${conf_path[$OS]}"
  create_symlink "${conf_path[$OS]}" "$DOTFILES/gui/wezterm"
}
setup_kitty() {
  declare -A conf_path
  conf_path[win]="$HOME/AppData/Roaming/kitty"
  conf_path[lin]="$HOME/.config/kitty"

  heading kitty
  if [[ "$OS" == "win" ]]; then
    info "Skipping kitty package install on Windows (not supported by this script)."
  elif [[ "$OS" == "lin" ]]; then
    get kitty
  fi

  archive_config "${conf_path[$OS]}"
  create_symlink "${conf_path[$OS]}" "$DOTFILES/gui/kitty"
}
setup_mpv() {
  declare -A conf_path
  conf_path[win]="$HOME/AppData/Roaming/mpv"
  conf_path[lin]="$HOME/.config/mpv"

  heading mpv
  get mpv yt-dlp

  archive_config "${conf_path[$OS]}"
  create_symlink "${conf_path[$OS]}" "$DOTFILES/gui/mpv"
}
setup_sublime() {
  if [[ "$OS" != "win" ]]; then
    return
  fi

  declare -A conf_path
  conf_path[win]="$HOME/AppData/Roaming/Sublime Text/Packages"
  conf_path[win_scoop]="$HOME/scoop/persist/sublime-text/Data/Packages"
  # C:/Users/hasan/scoop/persist/sublime-text/Data/Packages

  heading sublime
  get extras/sublime-text

  if [[ "$HAS_SCOOP" == "true" && "$OS" == "win" ]]; then
    mkdir -p "${conf_path[win_scoop]}"
    rm -rf "${conf_path[win_scoop]}/User"
    rm -rf "${conf_path[win_scoop]}/Theme - One Dark"

    create_symlink "${conf_path[win_scoop]}/User" "$DOTFILES/gui/sublime_text/User"
    create_symlink "${conf_path[win_scoop]}/Theme - One Dark" "$DOTFILES/gui/sublime_text/theme"
  # elif [[ "$OS" == "win" ]]; then
  #   mkdir -p "${conf_path[$OS]}"
  #   rm -rf "${conf_path[$OS]}/User"
  #   rm -rf "${conf_path[$OS]}/Theme - One Dark"

  #   create_symlink "'${conf_path[$OS]}/User'" "$DOTFILES/gui/sublime_text/User"
  #   create_symlink "'${conf_path[$OS]}/Theme - One Dark'" "$DOTFILES/gui/sublime_text/theme"
  fi

  info "Tip: Press ctrl+shift+p => And install package controll"
}
setup_antigravity() {
  if [[ "$OS" != "win" ]]; then
    return
  fi

  declare -A conf_path
  # conf_path[win]="$HOME/AppData/Roaming/Antigravity IDE/User"
  conf_path[win]="$HOME/scoop/apps/antigravity-ide/current/data/user-data/User"

  heading antigravity
  get extras/antigravity-ide

  mkdir -p "${conf_path[$OS]}"

  archive_config "${conf_path[$OS]}/keybindings.json"
  archive_config "${conf_path[$OS]}/settings.json"

  create_symlink "${conf_path[$OS]}/keybindings.json" "$DOTFILES/gui/antigravity/IDE/keybindings.json"
  create_symlink "${conf_path[$OS]}/settings.json" "$DOTFILES/gui/antigravity/IDE/settings.json"
}
install_various_gui_apps() {
  heading "Usefull GUI Apps"

  if [[ "$OS" == "win" ]]; then
    get extras/quicklook extras/instant-eyedropper

    # Install browser
    # ensure_installed extras/googlechrome chrome
    # ensure_installed extras/zen-browser zen
    # ensure_installed extras/insomnia insomnia
  fi
}

# ------------------------------------------------
# -- Language setups -----------------------------
# ------------------------------------------------
setup_node() {
  heading nodejs

  if is_installed "node" "Node.js"; then
    return 0
  fi

  if [[ "$PACKAGE_MANAGER" == "scoop" ]]; then
    get nodejs-lts
  elif [[ "$PACKAGE_MANAGER" == "pacman" ]]; then
    get nodejs npm
  fi
  # nodejs-lts relies on Scoop's env_add_path instead of shims, so npm is not
  # on PATH until a new shell starts. Add its directories to this shell too.
  # local node_dir="$HOME/scoop/apps/nodejs-lts/current"
  # export PATH="$node_dir:$node_dir/bin:$PATH"
  #
  # if is_installed "npm"; then
  #   error "npm is not available after installing nodejs-lts." return 1
  # fi
  #
  # info "Installing useful global npm packages..."
  # npm install -g yarn trash-cli live-server
}
setup_rust() {
  heading rust
  get rust
}
setup_python() {
  heading python
  get python
}

# TODO: tig lf alacritty windowsTerminal keypirinha
main() {
  setup_variables

  # CLI & TUI Apps
  setup_git
  setup_bash
  setup_node # Install notde earlier, some installation can be depend on node
  install_various_cli_apps
  setup_nvim
  setup_autohotkey
  setup_keymapper
  setup_neru
  setup_yazi
  setup_lazygit
  setup_pwsh
  setup_opencode
  # setup_ytm

  # GUI Apps
  setup_kitty
  setup_wezterm
  setup_mpv
  setup_antigravity
  # setup_sublime
  install_various_gui_apps

  # Language
  # setup_rust
  # setup_python

  compelteMessage
}

# scoop bucket add extras
# scoop install extras/vcredist2022
# pacman -S zen-browser-bin

main
