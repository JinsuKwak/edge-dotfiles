#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

install_vscode="no"
install_starship="no"
install_neovim_latest="no"
set_default_shell="no"
skip_packages="no"

usage() {
  cat <<'EOF'
Usage: ./setup.sh [options]

Edge-device dotfiles for Ubuntu/Jetson-style ARM64 Linux.
Television, Ghostty, and Homebrew casks are intentionally excluded.

Options:
  --install-vscode          Install VS Code GUI if code is missing.
  --install-starship        Install Starship to ~/.local/bin if missing.
  --install-neovim-latest   Install latest Neovim ARM64 tarball to ~/.local/opt.
  --set-default-shell       Change the login shell to zsh.
  --skip-packages           Skip apt package installation.
  -h, --help                Show this help.
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --install-vscode)
      install_vscode="yes"
      ;;
    --install-starship)
      install_starship="yes"
      ;;
    --install-neovim-latest)
      install_neovim_latest="yes"
      ;;
    --set-default-shell)
      set_default_shell="yes"
      ;;
    --skip-packages)
      skip_packages="yes"
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
  shift
done

have_sudo() {
  command -v sudo >/dev/null 2>&1
}

apt_install_available() {
  [ "$skip_packages" = "no" ] || return 0
  command -v apt-get >/dev/null 2>&1 || {
    echo "apt-get not found; skipping package installation."
    return 0
  }
  have_sudo || {
    echo "sudo not found; skipping package installation."
    return 0
  }

  sudo apt-get update

  local requested=(
    bash
    bat
    build-essential
    ca-certificates
    curl
    direnv
    fd-find
    fzf
    git
    jq
    less
    neovim
    openssh-server
    python3
    python3-venv
    ripgrep
    stow
    tmux
    unzip
    wget
    wl-clipboard
    xclip
    xsel
    yq
    zsh
  )
  local installable=()
  local pkg

  for pkg in "${requested[@]}"; do
    if apt-cache show "$pkg" >/dev/null 2>&1; then
      installable+=("$pkg")
    else
      echo "Skipping unavailable apt package: $pkg"
    fi
  done

  if [ "${#installable[@]}" -gt 0 ]; then
    sudo apt-get install -y "${installable[@]}"
  fi
}

ensure_local_bin() {
  mkdir -p "$HOME/.local/bin" "$HOME/.local/opt" "$HOME/.config" "$HOME/.cache/zsh" "$HOME/.local/state/zsh"
}

ensure_compat_symlinks() {
  if ! command -v fd >/dev/null 2>&1 && command -v fdfind >/dev/null 2>&1; then
    ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
  fi

  if ! command -v bat >/dev/null 2>&1 && command -v batcat >/dev/null 2>&1; then
    ln -sf "$(command -v batcat)" "$HOME/.local/bin/bat"
  fi
}

install_starship_if_requested() {
  [ "$install_starship" = "yes" ] || return 0
  command -v starship >/dev/null 2>&1 && return 0
  command -v curl >/dev/null 2>&1 || {
    echo "curl is required to install Starship." >&2
    return 1
  }

  curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$HOME/.local/bin"
}

install_neovim_latest_if_requested() {
  [ "$install_neovim_latest" = "yes" ] || return 0

  local archive="/tmp/nvim-linux-arm64.tar.gz"
  local target="$HOME/.local/opt/nvim-linux-arm64"

  command -v curl >/dev/null 2>&1 || {
    echo "curl is required to install latest Neovim." >&2
    return 1
  }

  curl -fL "https://github.com/neovim/neovim/releases/latest/download/nvim-linux-arm64.tar.gz" -o "$archive"
  rm -rf "$target"
  mkdir -p "$HOME/.local/opt"
  tar -xzf "$archive" -C "$HOME/.local/opt"
  ln -sf "$target/bin/nvim" "$HOME/.local/bin/nvim"
  rm -f "$archive"
}

install_vscode_if_requested() {
  [ "$install_vscode" = "yes" ] || return 0
  command -v code >/dev/null 2>&1 && return 0
  command -v wget >/dev/null 2>&1 || {
    echo "wget is required to install VS Code." >&2
    return 1
  }
  have_sudo || {
    echo "sudo is required to install VS Code." >&2
    return 1
  }

  local deb="/tmp/vscode-arm64.deb"
  wget "https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-arm64" -O "$deb"
  sudo apt-get install -y "$deb"
  rm -f "$deb"
}

enable_ssh_server() {
  command -v systemctl >/dev/null 2>&1 || return 0
  have_sudo || return 0
  systemctl list-unit-files ssh.service >/dev/null 2>&1 || return 0
  sudo systemctl enable --now ssh
}

link_dotfiles() {
  command -v stow >/dev/null 2>&1 || {
    echo "stow is required to link dotfiles." >&2
    return 1
  }

  python3 scripts/apply_theme.py
  stow -t "$HOME" starship tmux nvim zsh
}

install_tmux_plugins() {
  command -v git >/dev/null 2>&1 || return 0
  command -v tmux >/dev/null 2>&1 || return 0

  local plugin_dir="${XDG_DATA_HOME:-$HOME/.local/share}/tmux/plugins"
  local tpm_dir="$plugin_dir/tpm"

  if [ ! -d "$tpm_dir" ]; then
    mkdir -p "$plugin_dir"
    git clone https://github.com/tmux-plugins/tpm "$tpm_dir"
  fi

  if [ -x "$tpm_dir/bin/install_plugins" ]; then
    tmux start-server >/dev/null 2>&1 || true
    tmux source-file "$HOME/.config/tmux/tmux.conf" >/dev/null 2>&1 || true
    "$tpm_dir/bin/install_plugins" || true
  fi
}

change_default_shell_if_requested() {
  [ "$set_default_shell" = "yes" ] || return 0
  command -v zsh >/dev/null 2>&1 || {
    echo "zsh is not installed." >&2
    return 1
  }

  local zsh_path
  zsh_path="$(command -v zsh)"

  if ! grep -qx "$zsh_path" /etc/shells 2>/dev/null; then
    echo "$zsh_path" | sudo tee -a /etc/shells >/dev/null
  fi

  chsh -s "$zsh_path"
}

apt_install_available
ensure_local_bin
ensure_compat_symlinks
install_starship_if_requested
install_neovim_latest_if_requested
install_vscode_if_requested
enable_ssh_server
link_dotfiles
install_tmux_plugins
change_default_shell_if_requested

cat <<'EOF'

Edge dotfiles installed.

Open a new shell, or run:
  exec zsh

Start tmux:
  tmux new -s dev
EOF
