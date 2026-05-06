# Edge Device Dotfiles

Lightweight Ubuntu/Jetson dotfiles for SSH-first edge devices such as Jetson Orin Nano.

This is intentionally smaller than the Mac dotfiles:

- No Ghostty. Run Ghostty on your MacBook and SSH into the edge device.
- No Television (`tv`). It is not installed or linked.
- No Homebrew requirement. The setup script uses `apt` and small optional direct installs.
- Included: `zsh`, `tmux`, `Starship`, `Neovim/LazyVim`, `fzf`, `fd`, `ripgrep`, `bat`, `stow`, SSH server setup, and Linux clipboard helpers.

## Quick Install On Jetson

From your MacBook, copy this folder to the Jetson:

```bash
scp -r ~/Documents/edge-device-dotfiles <user>@<jetson-ip>:~/edge-device-dotfiles
```

Then SSH in and run setup:

```bash
ssh <user>@<jetson-ip>
cd ~/edge-device-dotfiles
./setup.sh --install-starship --install-neovim-latest
```

Optional: make `zsh` the login shell too:

```bash
./setup.sh --install-starship --install-neovim-latest --set-default-shell
```

Optional: install VS Code GUI on the Jetson itself:

```bash
./setup.sh --install-vscode
```

For normal MacBook-to-Jetson development, you do not need VS Code installed on the Jetson. VS Code on the Mac installs and runs VS Code Server over SSH automatically.

## Setup Script Options

```bash
./setup.sh [options]
```

Options:

- `--install-vscode`: install VS Code GUI if `code` is missing.
- `--install-starship`: install Starship to `~/.local/bin` if missing.
- `--install-neovim-latest`: install latest Neovim ARM64 tarball to `~/.local/opt`.
- `--set-default-shell`: change login shell to `zsh`.
- `--skip-packages`: skip `apt` package installation and only link dotfiles.

The script enables `ssh.service` when systemd is available.

## First Boot SSH Setup

On the Jetson, find the IP address:

```bash
hostname -I
```

If SSH is not enabled yet:

```bash
sudo apt update
sudo apt install -y openssh-server
sudo systemctl enable --now ssh
```

From your MacBook:

```bash
ssh <user>@<jetson-ip>
```

If this works, add a host alias on the MacBook:

```sshconfig
Host jetson
  HostName <jetson-ip>
  User <user>
  ServerAliveInterval 30
  ServerAliveCountMax 4
```

The file is:

```bash
~/.ssh/config
```

Then connect with:

```bash
ssh jetson
```

## SSH Key Login

If you do not already have an SSH key on the MacBook:

```bash
ssh-keygen -t ed25519 -C "macbook-to-jetson"
```

Copy the key to the Jetson:

```bash
ssh-copy-id <user>@<jetson-ip>
```

If `ssh-copy-id` is not installed on macOS:

```bash
cat ~/.ssh/id_ed25519.pub | ssh <user>@<jetson-ip> 'mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys'
```

After that, `ssh jetson` should not ask for the account password.

## VS Code From Another Computer

Recommended workflow:

1. Install VS Code on your MacBook or other main computer.
2. Install the `Remote - SSH` extension.
3. Open Command Palette.
4. Run `Remote-SSH: Connect to Host...`.
5. Choose `jetson`.
6. Open a folder such as `~/projects` or `~/edge-device-dotfiles`.

The integrated terminal inside VS Code will run on the Jetson, not on your Mac.

You can also open from a Mac terminal:

```bash
code --remote ssh-remote+jetson ~/projects
```

## VS Code On The Jetson Itself

This is only useful if the Jetson has a desktop session, monitor, keyboard, or X/Wayland forwarding setup.

Install it with:

```bash
./setup.sh --install-vscode
```

The script downloads the official Linux ARM64 `.deb` build from:

```text
https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-arm64
```

VS Code's own download page lists Linux `.deb` builds for ARM64.

## Typical Terminal Workflow

From MacBook Ghostty or any terminal:

```bash
ssh jetson
tmux new -s dev
```

Inside tmux:

```bash
nvim
```

Useful tmux keys:

- Prefix: `Ctrl+a`
- New window: `Ctrl+a c`
- Split horizontal: `Ctrl+a |`
- Split vertical: `Ctrl+a -`
- Move panes: `Ctrl+h/j/k/l`
- Copy mode: `Ctrl+a [`
- Reload config: `Ctrl+a r`

For nested tmux, keep local tmux on `Ctrl+a` and remote tmux on the default `Ctrl+b`, or only run tmux on the Jetson.

## Notes For Jetson

- JetPack 6 / Ubuntu 22.04 is the cleanest target.
- JetPack 5 / Ubuntu 20.04 can work, but packaged Neovim may be old. Use `--install-neovim-latest`.
- Some LazyVim tools download language servers on first Neovim launch, so the Jetson needs internet for first setup.
- Nerd Font icons render based on the font in your local terminal. If you SSH from MacBook Ghostty with JetBrains Mono Nerd Font, the remote prompt icons render fine.

## Validate

```bash
bash -n setup.sh
zsh -n zsh/.zshenv zsh/.config/zsh/.zprofile zsh/.config/zsh/.zshrc
sh -n starship/.config/starship/scripts/mise-tools.sh tmux/.config/tmux/apply-theme.sh tmux/.config/tmux/scripts/current-path.sh tmux/.config/tmux/scripts/refresh-pane-spinner.sh tmux/.config/tmux/scripts/copy-to-clipboard.sh
python3 -m py_compile scripts/apply_theme.py
python3 scripts/apply_theme.py
```
