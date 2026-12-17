#!/usr/bin/env bash
# Restore the extra configs saved under extras/ (and the root home dotfiles)
# that the rsync in install.sh does not copy. ./install.sh calls this itself.
# Safe to re-run: any file it would overwrite is first moved to
# ~/.dotfiles-restore-backup-<timestamp>/.
#
# Usage:
#   ./restore-extras.sh            restore everything
#   ./restore-extras.sh --dry-run  show what would be copied
set -euo pipefail

DOTFILES="$(cd "$(dirname "$0")" && pwd)"
DRY=0
[[ "${1:-}" == "--dry-run" ]] && DRY=1
BACKUP="$HOME/.dotfiles-restore-backup-$(date +%Y%m%d-%H%M%S)"

# True when src and dst already match, including broken symlinks.
# diff -rq follows links and reports "No such file" for the skill symlinks
# that point at ~/.agents, which made every re-run look like a change.
already_same() {
  local src="$1" dst="$2" delta
  if [[ -L "$src" || -L "$dst" ]]; then
    [[ -L "$src" && -L "$dst" && "$(readlink "$src")" == "$(readlink "$dst")" ]]
    return
  fi
  if [[ -d "$src" ]]; then
    [[ -d "$dst" ]] || return 1
    delta="$(rsync -ani --delete "${src}/" "${dst}/")" || return 1
    [[ -z "$delta" ]]
    return
  fi
  cmp -s "$src" "$dst"
}

put() { # put <repo-relative source> <absolute destination>
  local src="$DOTFILES/$1" dst="$2"
  [[ -e "$src" || -L "$src" ]] || { echo "skip (missing in repo): $1"; return 0; }
  if [[ $DRY == 1 ]]; then echo "would copy $1 -> $dst"; return 0; fi
  if [[ -e "$dst" || -L "$dst" ]] && ! already_same "$src" "$dst"; then
    mkdir -p "$BACKUP/$(dirname "${dst#"$HOME"/}")"
    mv "$dst" "$BACKUP/${dst#"$HOME"/}"
  fi
  if already_same "$src" "$dst"; then
    echo "unchanged $1"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  rm -rf "$dst"
  cp -Rp "$src" "$dst"
  echo "restored $1 -> $dst"
}

# Home shell dotfiles
for f in .p10k.zsh .zprofile .zshenv .bash_profile .profile .tcshrc; do
  put "$f" "$HOME/$f"
done
put "home-gitignore" "$HOME/.gitignore"

# Hand-written scripts in ~/.local/bin
for f in cursor cursor-plan; do
  put "extras/local-bin/$f" "$HOME/.local/bin/$f"
done
[[ $DRY == 1 ]] || chmod +x "$HOME/.local/bin/cursor" "$HOME/.local/bin/cursor-plan" 2>/dev/null || true
put "extras/local-src/brawlhatfix" "$HOME/.local/src/brawlhatfix"

# Cursor editor settings
CU="Library/Application Support/Cursor/User"
put "extras/$CU/settings.json" "$HOME/$CU/settings.json"
put "extras/$CU/keybindings.json" "$HOME/$CU/keybindings.json"
put "extras/$CU/snippets" "$HOME/$CU/snippets"

# Cursor agent config (~/.cursor). mcp.json is NOT in the repo (has an auth header).
put "extras/cursor/hooks.json" "$HOME/.cursor/hooks.json"
for d in commands rules agents skills; do
  put "extras/cursor/$d" "$HOME/.cursor/$d"
done

# Claude Code and shared agent skills
put "extras/claude/settings.json" "$HOME/.claude/settings.json"
put "extras/claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
put "extras/claude/skills" "$HOME/.claude/skills"
put "extras/agents/skills" "$HOME/.agents/skills"

# Warp
put "extras/warp" "$HOME/.warp"

# opencode (~/.config/opencode is excluded from install.sh on purpose)
put "extras/config/opencode" "$HOME/.config/opencode"
echo "Note: ~/.config/opencode/skills symlinks are listed in extras/config/opencode/skills-symlinks.txt;"
echo "      re-run opencode's skill sync (bin/sync-cursor-skills.py) to recreate them."

if [[ $DRY == 0 && -d "$BACKUP" ]]; then
  echo "Previous versions of overwritten files were moved to $BACKUP"
fi

# install.sh prints the full manual checklist itself.
if [[ "${DOTFILES_INSTALL_CHILD:-0}" == 1 ]]; then
  exit 0
fi

cat <<'EOF'

Not restored by this script alone. ./install.sh installs tools and attempts services:
- Homebrew packages: brew bundle install --file=Brewfile
- Kanata LaunchDaemon: the reference copy is
  .config/kanata/com.mitel.kanata.installed.plist (what batcave had installed).
  install-service.sh installs .config/kanata/com.mitel.kanata.plist plus the
  kanata-mitel-launch wrapper, and rewrites the Homebrew prefix for this Mac.
- Secrets (SSH keys, ~/.env, ~/.cloudflared, auth files, ~/.cursor/mcp.json):
  copy them back from your private archive.
EOF
