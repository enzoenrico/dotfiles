#!/usr/bin/env bash
# Fresh-Mac setup: Homebrew, tool bootstrap, dotfiles, and user services.
# Safe to re-run. macOS /bin/bash is 3.2, so this script stays compatible with it.
#
#   ./install.sh                 full setup
#   ./install.sh --configs-only  copy configs and restore extras only
#   ./install.sh --skip-brew     skip Command Line Tools, Homebrew, and brew bundle
#   ./install.sh --skip-extras   do not run restore-extras.sh
#   ./install.sh --skip-services do not install LaunchAgents or the Kanata daemon
#   ./install.sh --dry-run       print actions without changing the machine
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"

DRY=0
SKIP_BREW=0
CONFIGS_ONLY=0
SKIP_EXTRAS=0
SKIP_SERVICES=0
MANUAL=()
BACKUP_ROOT=""
KANATA_INSTALLED=0
BORDERS_WATCHER_INSTALLED=0

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

With no options, install Command Line Tools (if needed), Homebrew packages
from the Brewfile, non-Homebrew tools the configs expect, dotfiles, extras,
and user LaunchAgents.

Options:
  --configs-only    Copy configs and run restore-extras.sh only
  --skip-brew       Skip Xcode Command Line Tools, Homebrew, and brew bundle
  --skip-extras     Do not run restore-extras.sh
  --skip-services   Do not install LaunchAgents, the Kanata daemon, or open apps
  --dry-run         Print what would happen without changing the machine
  -h, --help        Show this help
EOF
}

manual() {
  MANUAL[${#MANUAL[@]}]="$1"
  printf 'needs attention: %s\n' "$1"
}

step() {
  printf '\n==> %s\n' "$1"
}

is_macos() {
  [[ "$(uname -s)" == "Darwin" ]]
}

backup_path() {
  local dst="$1"
  local rel parent
  [[ -e "$dst" || -L "$dst" ]] || return 0
  if [[ -z "$BACKUP_ROOT" ]]; then
    BACKUP_ROOT="$HOME/.dotfiles-install-backup-$(date +%Y%m%d-%H%M%S)"
  fi
  rel="${dst#"$HOME"/}"
  parent="$(dirname "$rel")"
  mkdir -p "$BACKUP_ROOT/$parent"
  cp -Rp "$dst" "$BACKUP_ROOT/$rel"
  printf 'backed up %s\n' "$dst"
}

copy_file() {
  local src="$1" dst="$2"
  if [[ ! -f "$src" ]]; then
    printf 'skip missing %s\n' "$src"
    return 0
  fi
  if [[ "$DRY" == 1 ]]; then
    printf 'would copy %s -> %s\n' "$src" "$dst"
    return 0
  fi
  if [[ -e "$dst" || -L "$dst" ]] && ! cmp -s "$src" "$dst" 2>/dev/null; then
    backup_path "$dst"
  fi
  mkdir -p "$(dirname "$dst")"
  cp -p "$src" "$dst"
}

ensure_clone() {
  local url="$1" dest="$2"
  if [[ -d "$dest/.git" ]]; then
    printf 'present %s\n' "$dest"
    return 0
  fi
  if [[ -e "$dest" ]]; then
    printf 'leaving existing %s\n' "$dest"
    return 0
  fi
  if [[ "$DRY" == 1 ]]; then
    printf 'would clone %s -> %s\n' "$url" "$dest"
    return 0
  fi
  if ! command -v git >/dev/null 2>&1; then
    manual "git is missing, so this was not cloned: $url"
    return 0
  fi
  git clone --depth 1 "$url" "$dest"
}

load_brew_shellenv() {
  local brew_bin=""
  if [[ -x /opt/homebrew/bin/brew ]]; then
    brew_bin=/opt/homebrew/bin/brew
  elif [[ -x /usr/local/bin/brew ]]; then
    brew_bin=/usr/local/bin/brew
  elif command -v brew >/dev/null 2>&1; then
    brew_bin="$(command -v brew)"
  else
    return 1
  fi
  # shellcheck disable=SC1090
  eval "$("$brew_bin" shellenv)"
}

can_sudo() {
  sudo -n true 2>/dev/null
}

ensure_clt() {
  if [[ "$DRY" == 1 ]]; then
    echo "would install Xcode Command Line Tools when they are missing, then wait"
    return 0
  fi
  if xcode-select -p >/dev/null 2>&1; then
    echo "Xcode Command Line Tools already installed."
    return 0
  fi
  echo "Opening the Xcode Command Line Tools installer."
  xcode-select --install || true
  if [[ ! -t 0 ]]; then
    manual "Finish the Command Line Tools installer dialog, then re-run ./install.sh."
    return 1
  fi
  echo "Waiting for Command Line Tools to finish installing..."
  local waited=0
  while ! xcode-select -p >/dev/null 2>&1; do
    if [[ "$waited" -ge 1800 ]]; then
      manual "Timed out waiting for Command Line Tools. Finish the installer, then re-run ./install.sh."
      return 1
    fi
    sleep 5
    waited=$((waited + 5))
    if [[ $((waited % 30)) -eq 0 ]]; then
      printf '  still waiting (%ss)\n' "$waited"
    fi
  done
  echo "Command Line Tools are ready."
}

ensure_homebrew() {
  if [[ "$DRY" == 1 ]]; then
    echo "would install Homebrew when missing and load brew shellenv"
    echo "would run: brew bundle install --file=$REPO_DIR/Brewfile"
    return 0
  fi
  export NONINTERACTIVE=1
  if ! load_brew_shellenv; then
    echo "Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
    if ! load_brew_shellenv; then
      manual "Homebrew install did not put brew on PATH. Re-run ./install.sh after it is available."
      return 1
    fi
  else
    echo "Homebrew already installed ($(brew --prefix))."
  fi
  if [[ ! -f "$REPO_DIR/Brewfile" ]]; then
    echo "No Brewfile at $REPO_DIR/Brewfile"
    return 0
  fi
  echo "Installing Brewfile packages..."
  if ! brew bundle install --file="$REPO_DIR/Brewfile"; then
    manual "brew bundle reported an error. Re-run ./install.sh to retry the remaining packages."
  fi
}

ensure_oh_my_zsh() {
  ensure_clone "https://github.com/ohmyzsh/ohmyzsh.git" "$HOME/.oh-my-zsh"
  if [[ "$DRY" == 0 && ! -d "$HOME/.oh-my-zsh" ]]; then
    return 0
  fi
  if [[ "$DRY" == 0 ]]; then
    mkdir -p "$HOME/.oh-my-zsh/custom/plugins"
  fi
  ensure_clone \
    "https://github.com/zsh-users/zsh-autosuggestions.git" \
    "$HOME/.oh-my-zsh/custom/plugins/zsh-autosuggestions"
  if [[ ! -f /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
     && ! -f /usr/local/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
    ensure_clone \
      "https://github.com/zsh-users/zsh-syntax-highlighting.git" \
      "$HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting"
  else
    echo "zsh-syntax-highlighting comes from Homebrew."
  fi
}

ensure_nvm() {
  export NVM_DIR="$HOME/.nvm"
  ensure_clone "https://github.com/nvm-sh/nvm.git" "$NVM_DIR"
  if [[ "$DRY" == 1 ]]; then
    echo "would install the latest Node.js LTS with nvm when no default is set"
    return 0
  fi
  if [[ ! -s "$NVM_DIR/nvm.sh" ]]; then
    manual "nvm was not cloned, so Node.js was not installed."
    return 0
  fi
  # nvm.sh is not compatible with `set -u`, and `set` is global in bash 3.2.
  set +e
  set +u
  # shellcheck disable=SC1091
  . "$NVM_DIR/nvm.sh"
  local current nvm_rc
  nvm_rc=0
  current="$(nvm version default 2>/dev/null || true)"
  if [[ -z "$current" || "$current" == "N/A" || "$current" == "none" ]]; then
    nvm install --lts || nvm_rc=$?
    if [[ "$nvm_rc" -eq 0 ]]; then
      nvm alias default 'lts/*' || true
      echo "Installed Node.js LTS with nvm."
    fi
  else
    echo "nvm default Node is $current"
  fi
  set -e
  set -u
  if [[ "$nvm_rc" -ne 0 ]]; then
    manual "nvm could not install Node.js LTS. Run: nvm install --lts"
  fi
}

ensure_bun() {
  if [[ -x "$HOME/.bun/bin/bun" ]]; then
    echo "bun already installed."
    return 0
  fi
  if [[ "$DRY" == 1 ]]; then
    echo "would install bun into ~/.bun"
    return 0
  fi
  if ! curl -fsSL https://bun.sh/install | bash; then
    manual "bun install failed. Re-run: curl -fsSL https://bun.sh/install | bash"
  fi
}

ensure_rustup() {
  if [[ -x "$HOME/.cargo/bin/rustup" ]]; then
    echo "rustup already installed."
  elif [[ "$DRY" == 1 ]]; then
    echo "would install rustup with --no-modify-path and add rust-analyzer"
    return 0
  else
    if ! curl --proto '=https' --tlsv1.2 -fsSL https://sh.rustup.rs | sh -s -- -y --no-modify-path; then
      manual "rustup install failed. Neovim's Rust tools need rust-analyzer."
      return 0
    fi
  fi
  if [[ "$DRY" == 1 ]]; then
    return 0
  fi
  if [[ -x "$HOME/.cargo/bin/rustup" ]]; then
    "$HOME/.cargo/bin/rustup" component add rust-analyzer rustfmt clippy \
      || manual "rustup component add rust-analyzer failed."
  fi
}

ensure_uv_and_anifetch() {
  if [[ -x "$HOME/.local/bin/uv" ]] || command -v uv >/dev/null 2>&1; then
    echo "uv already installed."
  elif [[ "$DRY" == 1 ]]; then
    echo "would install uv and anifetch-cli"
    return 0
  else
    # The installer writes ~/.local/bin/env and env.fish, which the shell configs source.
    # Dotfiles are copied afterwards so those profile edits do not stick.
    if ! curl -LsSf https://astral.sh/uv/install.sh | sh; then
      manual "uv install failed, so anifetch was not installed."
      return 0
    fi
  fi
  if [[ "$DRY" == 1 ]]; then
    return 0
  fi
  export PATH="$HOME/.local/bin:$PATH"
  if [[ ! -f "$HOME/.local/bin/env" ]]; then
    cat >"$HOME/.local/bin/env" <<'EOF'
#!/bin/sh
# uv's installer normally writes this file. Recreate it if that step was skipped.
case ":${PATH}:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
EOF
  fi
  if [[ ! -f "$HOME/.local/bin/env.fish" ]]; then
    cat >"$HOME/.local/bin/env.fish" <<'EOF'
if not contains -- "$HOME/.local/bin" $PATH
    set -gx PATH "$HOME/.local/bin" $PATH
end
EOF
  fi
  if ! command -v uv >/dev/null 2>&1; then
    manual "uv is not on PATH, so anifetch was not installed."
    return 0
  fi
  if command -v anifetch >/dev/null 2>&1; then
    echo "anifetch already installed."
    return 0
  fi
  if ! uv tool install anifetch-cli; then
    manual "anifetch install failed. After chafa and ffmpeg are installed, run: uv tool install anifetch-cli"
  fi
}

ensure_miniconda() {
  if [[ -x "$HOME/miniconda3/bin/conda" ]]; then
    echo "Miniconda already installed."
    return 0
  fi
  if [[ "$DRY" == 1 ]]; then
    echo "would install Miniconda into ~/miniconda3"
    return 0
  fi
  local arch url tmp
  case "$(uname -m)" in
    arm64) arch="arm64" ;;
    x86_64) arch="x86_64" ;;
    *)
      manual "No Miniconda build for $(uname -m). Shell startup skips conda when ~/miniconda3 is absent."
      return 0
      ;;
  esac
  url="https://repo.anaconda.com/miniconda/Miniconda3-latest-MacOSX-${arch}.sh"
  tmp="$(mktemp)"
  echo "Installing Miniconda..."
  if curl -fsSL "$url" -o "$tmp" && bash "$tmp" -b -p "$HOME/miniconda3"; then
    rm -f "$tmp"
  else
    rm -f "$tmp"
    manual "Miniconda install failed. Shell startup skips conda when ~/miniconda3 is absent."
  fi
}

ensure_tpm() {
  ensure_clone "https://github.com/tmux-plugins/tpm" "$HOME/.tmux/plugins/tpm"
  if [[ "$DRY" == 1 ]]; then
    echo "would install TPM plugins from ~/.tmux.conf"
    return 0
  fi
  if [[ ! -x "$HOME/.tmux/plugins/tpm/bin/install_plugins" ]]; then
    manual "TPM is missing. Clone https://github.com/tmux-plugins/tpm into ~/.tmux/plugins/tpm and press prefix+I."
    return 0
  fi
  if ! command -v tmux >/dev/null 2>&1; then
    manual "tmux is not installed, so TPM plugins were not installed."
    return 0
  fi
  if ! "$HOME/.tmux/plugins/tpm/bin/install_plugins"; then
    manual "TPM plugin install failed. Inside tmux, press prefix+I."
  fi
}

ensure_neovim_plugins() {
  if [[ "$DRY" == 1 ]]; then
    echo "would run: nvim --headless '+Lazy! sync' +qa"
    return 0
  fi
  if ! command -v nvim >/dev/null 2>&1; then
    manual "neovim is not on PATH, so plugins were not synced."
    return 0
  fi
  if ! nvim --headless "+Lazy! sync" +qa; then
    manual "Neovim plugin sync failed. Open nvim and run :Lazy sync."
  fi
}

point_git_credential_helper() {
  local cfg="$HOME/.gitconfig"
  local gcm
  [[ -f "$cfg" ]] || return 0
  gcm="$(command -v git-credential-manager || true)"
  if [[ -z "$gcm" ]]; then
    manual "git-credential-manager is not on PATH. ~/.gitconfig still names it; brew bundle installs the cask."
    return 0
  fi
  if [[ "$DRY" == 1 ]]; then
    printf 'would point the git credential helper at %s\n' "$gcm"
    return 0
  fi
  python3 - "$cfg" "$gcm" <<'PY'
import os
import sys

path, gcm = sys.argv[1], sys.argv[2]
lines = open(path).read().splitlines(True)
out = []
replaced = False
for line in lines:
    stripped = line.strip()
    if not stripped.startswith("helper =") or stripped == "helper =":
        out.append(line)
        continue
    value = stripped.split("=", 1)[1].strip()
    # Keep an absolute helper that exists. Rewrite command names and stale paths
    # so GUI apps, which do not load Homebrew's PATH, can find the binary.
    if value and os.path.isabs(value) and os.path.exists(value):
        out.append(line)
        continue
    if not replaced:
        indent = line[: len(line) - len(line.lstrip())]
        out.append("%shelper = %s\n" % (indent, gcm))
        replaced = True
open(path, "w").write("".join(out))
PY
}

link_openjdk() {
  local prefix jdk
  if [[ "$DRY" == 1 ]]; then
    echo "would symlink Homebrew OpenJDK into /Library/Java/JavaVirtualMachines when sudo is available"
    return 0
  fi
  command -v brew >/dev/null 2>&1 || return 0
  prefix="$(brew --prefix openjdk 2>/dev/null || true)"
  jdk="${prefix}/libexec/openjdk.jdk"
  if [[ ! -d "$jdk" ]]; then
    return 0
  fi
  if can_sudo; then
    sudo mkdir -p /Library/Java/JavaVirtualMachines
    sudo ln -sfn "$jdk" /Library/Java/JavaVirtualMachines/openjdk.jdk
    echo "Linked Homebrew OpenJDK for /usr/libexec/java_home."
  else
    manual "Link Homebrew OpenJDK so /usr/libexec/java_home can see it: sudo ln -sfn \"$jdk\" /Library/Java/JavaVirtualMachines/openjdk.jdk"
  fi
}

install_configs() {
  if ! command -v rsync >/dev/null 2>&1; then
    echo "rsync is required to copy configs." >&2
    exit 1
  fi
  local rsync_opts
  rsync_opts=(-a)
  if [[ "$DRY" == 1 ]]; then
    rsync_opts+=(-n)
  else
    if [[ -z "$BACKUP_ROOT" ]]; then
      BACKUP_ROOT="$HOME/.dotfiles-install-backup-$(date +%Y%m%d-%H%M%S)"
    fi
    mkdir -p "$BACKUP_ROOT/config"
    rsync_opts+=(--backup --backup-dir="$BACKUP_ROOT/config")
  fi

  # /raycast/ is only the top-level ~/.config/raycast tree. Kanata's raycast
  # scripts, if they are ever added under .config/kanata/raycast, still copy.
  local excludes=(
    --exclude '.git'
    --exclude 'node_modules'
    --exclude '.cursor'
    --exclude '.tmp.*'
    --exclude '/raycast/'
    --exclude 'opencode'
    --exclude 'aider'
    --exclude 'vercel-plugin'
    --exclude 'automatic_backups'
    --exclude '.aider.*'
    --exclude 'configstore'
    --exclude 'nvim/nvim'
    --exclude 'kitty'
  )

  # rsync needs the destination to exist, including for --dry-run's preview.
  mkdir -p "$HOME/.config" "$HOME/.config/kitty"
  rsync "${rsync_opts[@]}" "${excludes[@]}" \
    "$REPO_DIR/.config/" "$HOME/.config/"
  rsync "${rsync_opts[@]}" --exclude 'kitty/' \
    "$REPO_DIR/.config/kitty/" "$HOME/.config/kitty/"

  copy_file "$REPO_DIR/.zshrc" "$HOME/.zshrc"
  copy_file "$REPO_DIR/.tmux.conf" "$HOME/.tmux.conf"
  copy_file "$REPO_DIR/.gitconfig" "$HOME/.gitconfig"
  copy_file "$REPO_DIR/.gitignore_global" "$HOME/.gitignore_global"

  if [[ ! -e "$HOME/.secrets.zsh" && ! -L "$HOME/.secrets.zsh" ]]; then
    copy_file "$REPO_DIR/.secrets.zsh.example" "$HOME/.secrets.zsh"
    if [[ "$DRY" == 0 ]]; then
      chmod 600 "$HOME/.secrets.zsh" || true
      manual "Edit ~/.secrets.zsh and replace the placeholder OpenRouter token. The file was created from .secrets.zsh.example."
    fi
  else
    echo "Leaving existing ~/.secrets.zsh in place."
  fi
}

installed_or_repo() {
  local home_path="$1" repo_path="$2"
  if [[ -x "$home_path" ]]; then
    printf '%s\n' "$home_path"
  else
    printf '%s\n' "$repo_path"
  fi
}

install_services() {
  local borders_installer kanata_service kanata_toggle
  borders_installer="$(installed_or_repo \
    "$HOME/.config/borders/install-watcher.sh" \
    "$REPO_DIR/.config/borders/install-watcher.sh")"
  kanata_service="$(installed_or_repo \
    "$HOME/.config/kanata/install-service.sh" \
    "$REPO_DIR/.config/kanata/install-service.sh")"
  kanata_toggle="$(installed_or_repo \
    "$HOME/.config/kanata/install-toggle.sh" \
    "$REPO_DIR/.config/kanata/install-toggle.sh")"

  if [[ -x "$borders_installer" ]]; then
    if [[ "$DRY" == 1 ]]; then
      echo "would run $borders_installer"
    elif "$borders_installer"; then
      BORDERS_WATCHER_INSTALLED=1
    else
      manual "Borders appearance watcher was not registered. AeroSpace still runs ~/.config/borders/bordersrc. Re-run ~/.config/borders/install-watcher.sh after Xcode Command Line Tools (and a codesign identity, if ad-hoc signing is blocked)."
    fi
  fi

  if [[ "$DRY" == 1 ]]; then
    echo "would run Kanata install-service.sh and install-toggle.sh when sudo -n succeeds"
    echo "would open AeroSpace and Karabiner-Elements so macOS can prompt for permissions"
    return 0
  fi

  if [[ -t 0 ]]; then
    sudo -v || true
  fi

  if can_sudo; then
    if [[ -x "$kanata_service" ]]; then
      if "$kanata_service"; then
        KANATA_INSTALLED=1
      else
        manual "Kanata LaunchDaemon install failed. Re-run ~/.config/kanata/install-service.sh."
      fi
    fi
    if [[ -x "$kanata_toggle" ]]; then
      if ! "$kanata_toggle"; then
        manual "Kanata passwordless toggle install failed. Re-run ~/.config/kanata/install-toggle.sh."
      fi
    fi
  else
    manual "Kanata's root LaunchDaemon was not installed. In Terminal, run: ~/.config/kanata/install-service.sh && ~/.config/kanata/install-toggle.sh"
  fi

  if [[ -d /Applications/AeroSpace.app ]]; then
    open -a AeroSpace || manual "Could not open AeroSpace. Open it once from /Applications so its login item and Accessibility prompt appear."
  fi
  if [[ -d "/Applications/Karabiner-Elements.app" ]]; then
    open -a "Karabiner-Elements" || manual "Could not open Karabiner-Elements. Open it once and approve the virtual HID driver."
  fi
}

print_checklist() {
  cat <<'EOF'

Manual steps that remain
-------------------------
macOS does not let this script grant TCC permissions or copy private keys.

1. System Settings → Privacy & Security → Accessibility: enable AeroSpace. Enable borders if macOS asks when the appearance watcher starts.
2. System Settings → Privacy & Security → Input Monitoring: enable the kanata binary and Karabiner-Elements. Quit Karabiner-Elements while Kanata owns the built-in keyboard.
3. Open Karabiner-Elements and approve its system extension / virtual HID driver if the setup wizard is waiting.
4. Edit ~/.secrets.zsh if the token is still the placeholder from .secrets.zsh.example.
5. Copy the private archive that is intentionally absent from this public repo: SSH keys, ~/.env, ~/.cloudflared/, ~/.cursor/mcp.json, ~/.grok/auth.json, ~/.grok/mcp_credentials.json, ~/.local/share/opencode/auth.json, and ~/.config/conductorscore/auth.json.
6. Sign in to GitHub CLI: gh auth login
7. Install full Xcode (App Store or xcodes) before iOS or SwiftUI work. Command Line Tools are enough for Homebrew and swiftc.
8. These paths are optional and are not downloaded: OrbStack (~/.orbstack), Flutter at ~/code/flutter, and a grok-build checkout at ~/code/open-source/grok-build.
9. AeroSpace service mode runs ~/.config/aerospace/presentation.sh. That script is not in this repo.
10. Kanata's Raycast script commands are not in this repo. Restore ~/.config/kanata/raycast from a private backup, then add that directory in Raycast → Settings → Extensions → Script Commands.
11. The Brewfile includes sketchybar because AeroSpace emits triggers. This repo has no bar config, so the menu bar is not started.
12. The first time a TypeScript or web file opens in Neovim, Mason downloads its language servers.
13. Log out and back in so AeroSpace's login item and the borders LaunchAgent start in a normal GUI session.
14. Re-run opencode skill sync after extras are restored: ~/.config/opencode/bin/sync-cursor-skills.py
EOF

  if [[ "$KANATA_INSTALLED" == 1 ]]; then
    echo "Kanata's LaunchDaemon was installed and started. Input Monitoring permission is still required."
  fi
  if [[ "$BORDERS_WATCHER_INSTALLED" == 1 ]]; then
    echo "Borders appearance watcher LaunchAgent was registered."
  fi
  if [[ ${#MANUAL[@]} -gt 0 ]]; then
    echo ""
    echo "Items recorded while this run was in progress:"
    local i=1
    local item
    for item in "${MANUAL[@]}"; do
      printf '  %s. %s\n' "$i" "$item"
      i=$((i + 1))
    done
  fi
  if [[ -n "$BACKUP_ROOT" && -d "$BACKUP_ROOT" ]]; then
    find "$BACKUP_ROOT" -depth -type d -empty -delete 2>/dev/null || true
    if [[ -d "$BACKUP_ROOT" ]]; then
      printf '\nBackups of files this run replaced: %s\n' "$BACKUP_ROOT"
    fi
  fi
  echo ""
  echo "Setup finished from $REPO_DIR"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY=1 ;;
    --skip-brew) SKIP_BREW=1 ;;
    --configs-only)
      CONFIGS_ONLY=1
      SKIP_BREW=1
      SKIP_SERVICES=1
      ;;
    --skip-extras) SKIP_EXTRAS=1 ;;
    --skip-services) SKIP_SERVICES=1 ;;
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

if ! is_macos && [[ "$DRY" == 0 && "$CONFIGS_ONLY" == 0 ]]; then
  echo "Tool installation runs on macOS. Use --configs-only to copy files, or --dry-run to preview." >&2
  exit 1
fi

step "Dotfiles setup ($REPO_DIR)"

if [[ "$CONFIGS_ONLY" == 0 && "$SKIP_BREW" == 0 ]]; then
  if is_macos || [[ "$DRY" == 1 ]]; then
    if [[ "$DRY" == 0 && -t 0 ]] && ! can_sudo; then
      echo "Homebrew and Kanata need an administrator password."
      sudo -v || manual "sudo was not granted. Homebrew may still prompt later; Kanata's daemon is skipped without sudo."
    fi
    step "Xcode Command Line Tools"
    ensure_clt || true
    step "Homebrew"
    ensure_homebrew || true
  fi
else
  step "Skipping Homebrew (--skip-brew or --configs-only)"
  if [[ "$DRY" == 0 ]] && is_macos; then
    load_brew_shellenv || true
  fi
fi

if [[ "$CONFIGS_ONLY" == 0 ]]; then
  step "Shell, language, and editor tools"
  if [[ "$DRY" == 0 ]]; then
    export PATH="$HOME/.local/bin:$HOME/.bun/bin:$HOME/.cargo/bin:$PATH"
  fi
  ensure_oh_my_zsh
  ensure_nvm || manual "Node.js bootstrap did not finish."
  ensure_bun
  ensure_rustup
  ensure_uv_and_anifetch
  if is_macos || [[ "$DRY" == 1 ]]; then
    ensure_miniconda
  fi
fi

step "Dotfiles"
install_configs

if [[ "$SKIP_EXTRAS" == 0 && -x "$REPO_DIR/restore-extras.sh" ]]; then
  step "Extra configs"
  if [[ "$DRY" == 1 ]]; then
    DOTFILES_INSTALL_CHILD=1 "$REPO_DIR/restore-extras.sh" --dry-run
  else
    DOTFILES_INSTALL_CHILD=1 "$REPO_DIR/restore-extras.sh"
  fi
fi

if [[ "$DRY" == 0 && -x "$HOME/.config/grok/ensure.sh" ]]; then
  "$HOME/.config/grok/ensure.sh" || true
fi

if [[ "$CONFIGS_ONLY" == 0 ]]; then
  step "Git, tmux, and Neovim"
  if [[ "$DRY" == 0 ]]; then
    export PATH="$HOME/.local/bin:$HOME/.bun/bin:$HOME/.cargo/bin:$PATH"
    if is_macos; then
      load_brew_shellenv || true
    fi
  fi
  if command -v git-lfs >/dev/null 2>&1; then
    if [[ "$DRY" == 1 ]]; then
      echo "would run: git lfs install --skip-repo"
    else
      git lfs install --skip-repo || manual "git lfs install failed."
    fi
  fi
  point_git_credential_helper
  if is_macos || [[ "$DRY" == 1 ]]; then
    link_openjdk
  fi
  ensure_tpm
  ensure_neovim_plugins
fi

if [[ "$SKIP_SERVICES" == 0 ]]; then
  if is_macos || [[ "$DRY" == 1 ]]; then
    step "LaunchAgents and apps"
    install_services
  fi
else
  step "Skipping services"
fi

print_checklist
