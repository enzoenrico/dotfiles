# dotfiles

Personal macOS config mirrored from `~/.config` and shell dotfiles.

## Fresh Mac

On a newly formatted Mac, clone this repo and run the setup script with no flags. It installs tools and copies configs. It is safe to run again later.

```bash
git clone git@github.com:enzoenrico/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

`./install.sh` does this, in order:

1. **Xcode Command Line Tools.** If they are missing, it opens the Apple installer and waits (up to 30 minutes) while you click through the dialog.
2. **Homebrew.** If `brew` is missing, it installs Homebrew non-interactively and loads `brew shellenv` for Apple Silicon (`/opt/homebrew`) or Intel (`/usr/local`). It then runs `brew bundle install --file="$REPO_DIR/Brewfile"`.
3. **Tools the configs expect that Homebrew does not install:**
   - Oh My Zsh, plus the `zsh-autosuggestions` plugin (and `zsh-syntax-highlighting` when the Brewfile copy is absent)
   - TPM and the plugins listed in `.tmux.conf`
   - nvm and the current Node.js LTS
   - bun, rustup (`rust-analyzer`, `rustfmt`, `clippy`), uv, and `anifetch-cli`
   - Miniconda into `~/miniconda3` (shell startup skips it when that directory is absent)
   - Neovim plugins via `nvim --headless '+Lazy! sync'`
   - `git lfs install` and a Homebrew `git-credential-manager` helper path
   - the OpenJDK symlink `/usr/libexec/java_home` needs, when `sudo` is available
4. **Configs.** `~/.config` (including Kitty), `.zshrc`, `.tmux.conf`, `.gitconfig`, and `.gitignore_global`. Existing files that differ are copied to `~/.dotfiles-install-backup-<timestamp>/` first.
5. **`restore-extras.sh`.** Shell rc files, Cursor, Claude, agent skills, Warp, opencode, and `~/.local` scripts. That script keeps its own backup directory.
6. **Services**, when `sudo` works: the borders appearance watcher LaunchAgent, the Kanata root LaunchDaemon, and the passwordless Kanata toggle. It also opens AeroSpace and Karabiner-Elements so macOS can show their permission prompts.

The script prints a checklist at the end. These steps stay manual:

- **Accessibility** for AeroSpace (and borders, if macOS asks).
- **Input Monitoring** for Kanata and Karabiner-Elements, plus Karabiner's virtual HID driver approval.
- **Secrets**, which are not in this public repo: edit `~/.secrets.zsh` (created from `.secrets.zsh.example` when missing), and copy SSH keys, `~/.env`, `~/.cloudflared/`, `~/.cursor/mcp.json`, `~/.grok/auth.json`, `~/.grok/mcp_credentials.json`, `~/.local/share/opencode/auth.json`, and `~/.config/conductorscore/auth.json` from a private archive.
- `gh auth login`, full Xcode for iOS work, and a logout so login items start cleanly.
- Optional paths the shell already tolerates when missing: OrbStack, `~/code/flutter`, and `~/code/open-source/grok-build`.
- `~/.config/aerospace/presentation.sh` is referenced by AeroSpace service mode and is not in this repo.
- Kanata's Raycast script directory is not in this repo. The Brewfile includes sketchybar because AeroSpace emits triggers, but there is no bar config here, so the bar is not started.
- The first TypeScript file opened in Neovim lets Mason download language servers.

### Flags

```bash
./install.sh --dry-run        # print actions, do not change the machine
./install.sh --configs-only   # copy configs and run restore-extras.sh only
./install.sh --skip-brew      # skip Command Line Tools, Homebrew, and brew bundle
./install.sh --skip-extras    # do not run restore-extras.sh
./install.sh --skip-services  # do not install LaunchAgents or open AeroSpace / Karabiner
./install.sh --help
```

The default `./install.sh` is the full setup. `--configs-only` also implies `--skip-brew` and `--skip-services`.

## Day to day

```bash
# After editing live ~/.config (or shell dotfiles): mirror into this repo
./sync.sh
git add -A && git commit -m "Sync configs from live home"

# API keys (not in git). install.sh copies the example only when ~/.secrets.zsh is missing.
cp .secrets.zsh.example ~/.secrets.zsh
```

`sync.sh` rsyncs applicable dirs from `~/.config/` into `.config/` (see excludes in the script), with Kitty synced explicitly from `~/.config/kitty/`.
`install.sh` pushes the repo copy back to `~/.config/` on a new machine, including Kitty into `~/.config/kitty/`.

## What is tracked

- Neovim, Karabiner, **Kanata** (keyboard remapping + service installers), Aerospace, borders, WezTerm, Ghostty, Kitty, fastfetch, scripts, Swift formatter config, fish, gh, and related essentials under `.config/` (iTerm2 App Support is excluded — it lives in `~/Library`)
- **Kitty** — `.config/kitty/kitty.conf` plus macOS appearance themes (`dark-theme.auto.conf`, `light-theme.auto.conf`, `no-preference-theme.auto.conf`; light/no-preference use Solarized Light) and `themes.conf` (Vesper palette reference)
- `.zshrc`, `.tmux.conf`, `.gitconfig`, `.gitignore_global`, and the other shell rc files restored by `restore-extras.sh`
- **Grok** — `install.sh` and interactive zsh point `~/.local/bin/grok` at `~/code/open-source/grok-build` and set `[cli] backend = "cursor"` in `~/.grok/config.toml` when either the fork or `~/.grok` exists

## What is excluded

Top-level Raycast extensions (`~/.config/raycast/`), opencode `node_modules`, aider history, Karabiner automatic backups, and local secrets (`~/.secrets.zsh`).

## Kanata

`./install.sh` runs these when passwordless `sudo` works (it asks for an administrator password at the start when a terminal is attached). Otherwise run them yourself:

```bash
~/.config/kanata/install-service.sh   # root LaunchDaemon
~/.config/kanata/install-toggle.sh    # passwordless sudo helper
```

The LaunchDaemon plist in the repo uses `/opt/homebrew`. `install-service.sh` rewrites that prefix to `/usr/local` on Intel Macs. The reference plist `.config/kanata/com.mitel.kanata.installed.plist` is the copy that was installed on batcave; nothing installs that file automatically.

Raycast script commands for the toggle are not stored in this repo. If you have them in a private backup, restore `~/.config/kanata/raycast/` and add that directory in Raycast: **Settings → Extensions → Script Commands → Add Directories**.

## Extra configs

`./install.sh` calls `./restore-extras.sh`. Run the extras script by itself only when you want configs without a tool install. `./restore-extras.sh --dry-run` previews the copy. Overwritten files move to `~/.dotfiles-restore-backup-<timestamp>/`.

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

- `extras/config/opencode/skills-symlinks.txt` lists the symlinks in `~/.config/opencode/skills` and where they pointed. They were not copied because most pointed into the Cursor plugin cache, and 93 were already broken. Re-run `~/.config/opencode/bin/sync-cursor-skills.py` to recreate them.
- `extras/cursor/skills/NESTED-REPOS.txt` records the upstream repos of two skills that were git clones. Their `.git` folders were not copied.
- `extras/stashes/stash-*.patch` are the six local stashes that existed on batcave, exported as patches. Apply one with `git apply extras/stashes/stash-N.patch`.
- `Brewfile` lists Homebrew taps, formulae, casks, and VS Code extensions. `./install.sh` installs them. To install only packages: `brew bundle install --file=Brewfile`.
- Not in this repo because it is public: `~/.cursor/mcp.json` (contains an Authorization header), SSH keys, `~/.env`, `~/.cloudflared/`, and auth files (`~/.grok/auth.json`, `~/.grok/mcp_credentials.json`, `~/.local/share/opencode/auth.json`, `~/.config/conductorscore/auth.json`). Keep those in a private backup.
