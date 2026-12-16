# dotfiles

Personal macOS config mirrored from `~/.config` and shell dotfiles.

## Quick start

```bash
# New machine: install repo configs into home
./install.sh

# After editing live ~/.config (or shell dotfiles): mirror into this repo
./sync.sh
git add -A && git commit -m "Sync configs from live home"

# API keys (not in git)
cp .secrets.zsh.example ~/.secrets.zsh
# Edit ~/.secrets.zsh with real values
```

`sync.sh` rsyncs applicable dirs from `~/.config/` into `.config/` (see excludes in the script), with Kitty synced explicitly from `~/.config/kitty/`.
`install.sh` pushes the repo copy back to `~/.config/` on a new machine, including Kitty into `~/.config/kitty/`.

## What is tracked

- Neovim, Karabiner, **Kanata** (keyboard remapping + Raycast toggle scripts), Aerospace, borders, WezTerm, fastfetch, scripts, Swift formatter config, fish, gh, and related essentials under `.config/` (iTerm2 App Support is excluded — it lives in `~/Library`)
- **Kitty** — `.config/kitty/kitty.conf` plus macOS appearance themes (`dark-theme.auto.conf`, `light-theme.auto.conf`, `no-preference-theme.auto.conf`; light/no-preference use Solarized Light) and `themes.conf` (Vesper palette reference)
- `.zshrc`, `.tmux.conf`, `.gitconfig`, `.gitignore_global`
- **Grok** — `install.sh` and interactive zsh point `~/.local/bin/grok` at `~/code/open-source/grok-build` and set `[cli] backend = "cursor"` in `~/.grok/config.toml`

## What is excluded

Top-level Raycast extensions (`~/.config/raycast/`), opencode `node_modules`, aider history, Karabiner automatic backups, and local secrets (`~/.secrets.zsh`).

## Kanata toggle (Raycast)

After `./install.sh` on a new machine:

```bash
~/.config/kanata/install-service.sh   # root LaunchDaemon (once)
~/.config/kanata/install-toggle.sh      # passwordless sudo helper (once)
```

In Raycast: **Settings → Extensions → Script Commands → Add Directories** → `~/.config/kanata/raycast/`. Use **Toggle Kanata** (optionally assign a hotkey).


## Extra configs backed up before the Dec 2026 factory reset

These live outside the `~/.config` mirror, so `sync.sh` and `install.sh` do not touch them.
Run `./install.sh` first, then `./restore-extras.sh` (or `./restore-extras.sh --dry-run` to preview).
`restore-extras.sh` moves any file it would overwrite into `~/.dotfiles-restore-backup-<timestamp>/`.

| In this repo | Restored to |
| --- | --- |
| `.p10k.zsh`, `.zprofile`, `.zshenv`, `.bash_profile`, `.profile`, `.tcshrc` | same name in `~` |
| `home-gitignore` | `~/.gitignore` (named differently so it does not replace this repo's own `.gitignore`) |
| `extras/local-bin/cursor`, `extras/local-bin/cursor-plan` | `~/.local/bin/` |
| `extras/local-src/brawlhatfix/` | `~/.local/src/brawlhatfix/` |
| `extras/Library/Application Support/Cursor/User/` | `~/Library/Application Support/Cursor/User/` (settings, keybindings, snippets) |
| `extras/cursor/{hooks.json,commands,rules,agents,skills}` | `~/.cursor/` |
| `extras/claude/{settings.json,CLAUDE.md,skills}` | `~/.claude/` |
| `extras/agents/skills/` | `~/.agents/skills/` |
| `extras/warp/` | `~/.warp/` |
| `extras/config/opencode/` | `~/.config/opencode/` |

Notes:

- `.config/kanata/com.mitel.kanata.installed.plist` is a reference copy of the LaunchDaemon that was installed at `/Library/LaunchDaemons/com.mitel.kanata.plist` on batcave. It runs kanata directly. The repo's `.config/kanata/com.mitel.kanata.plist` and `install-service.sh` use the `kanata-mitel-launch` wrapper instead. Nothing installs the reference copy automatically.
- `extras/config/opencode/skills-symlinks.txt` lists the symlinks in `~/.config/opencode/skills` and where they pointed. They were not copied because most pointed into the Cursor plugin cache, and 93 were already broken. Re-run `~/.config/opencode/bin/sync-cursor-skills.py` to recreate them.
- `extras/cursor/skills/NESTED-REPOS.txt` records the upstream repos of two skills that were git clones. Their `.git` folders were not copied.
- `extras/stashes/stash-*.patch` are the six local stashes that existed on batcave, exported as patches. Apply one with `git apply extras/stashes/stash-N.patch`.
- `Brewfile` lists Homebrew taps, formulae, casks, and VS Code extensions. Install them with `brew bundle install --file=Brewfile`.
- Not in this repo because it is public: `~/.cursor/mcp.json` (contains an Authorization header), SSH keys, `~/.env`, `~/.cloudflared/`, and auth files (`~/.grok/auth.json`, `~/.grok/mcp_credentials.json`, `~/.local/share/opencode/auth.json`, `~/.config/conductorscore/auth.json`). Keep those in a private backup.
