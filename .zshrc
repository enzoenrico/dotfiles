# Homebrew before tmux autostart (Apple Silicon and/or Intel prefixes)
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"
_zsh_config="${XDG_CONFIG_HOME:-$HOME/.config}/zsh"
[[ -f "$_zsh_config/00-tty.zsh" ]] && source "$_zsh_config/00-tty.zsh"
[[ -f "$_zsh_config/05-kanata.zsh" ]] && source "$_zsh_config/05-kanata.zsh"
[[ -f "$_zsh_config/30-grok.zsh" ]] && source "$_zsh_config/30-grok.zsh"

# Powerlevel10k instant prompt (needs a real TTY; skip IDE zsh-env capture)
if _zsh_terminal_ready && [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Tmux first (before OMZ/nvm/conda/anifetch) so Cursor/Kitty enter tmux immediately
_zsh_guard_job_control_setopt
[[ -f "$_zsh_config/20-tmux.zsh" ]] && source "$_zsh_config/20-tmux.zsh"
_zsh_tmux_autostart

# Path to your Oh My Zsh installation.
export ZSH="$HOME/.oh-my-zsh"

plugins=(
	git
	zsh-autosuggestions
)

ZSH_THEME="robbyrussell"

if [[ -f "$ZSH/oh-my-zsh.sh" ]]; then
  source "$ZSH/oh-my-zsh.sh"
fi

# Prefer Homebrew Python over the system Python shipped by macOS.
# Brewfile tracks 3.13 and 3.11; keep 3.14 first when a newer formula is linked.
for _py_prefix in /opt/homebrew /usr/local; do
  for _py in python@3.14 python@3.13 python@3.11; do
    if [[ -d "$_py_prefix/opt/$_py/libexec/bin" ]]; then
      export PATH="$_py_prefix/opt/$_py/libexec/bin:$_py_prefix/bin:$PATH"
      break 2
    fi
  done
done
unset _py_prefix _py

_zsh_syntax=""
for _zsh_syntax in \
  /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  /usr/local/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  "$ZSH/custom/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
do
  if [[ -f "$_zsh_syntax" ]]; then
    source "$_zsh_syntax"
    break
  fi
done
unset _zsh_syntax

alias sail="./vendor/bin/sail"
alias ff='nvim $(fzf --preview="bat --color=always {}")'
alias venv="python3 -m venv .venv && source ./.venv/bin/activate"
alias lg="lazygit"
alias rbd="./$HOME/dotfiles/scripts/develop-rebase.sh"
alias leet="nvim -c :Leet daily"

# Launch the alternative Neovim worktree without touching the default config.
nvim-web() {
  XDG_CONFIG_HOME="$HOME/dotfiles-neovim-web-ui/.config" \
    XDG_DATA_HOME="$HOME/.local/share/nvim-web-ui" \
    XDG_CACHE_HOME="$HOME/.cache/nvim-web-ui" \
    XDG_STATE_HOME="$HOME/.local/state/nvim-web-ui" \
    command nvim "$@"
}

# Fuzzy git switch: `gswf hyd-` or `gswf 7579`
gswf() {
  local branch
  branch=$(git branch --format='%(refname:short)' | fzf --query="${1:-}" -i)
  [[ -n $branch ]] && git switch "$branch"
}
alias ndiff="nvim -c :DiffviewOpen ."
alias oc="opencode"



export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

autoload -Uz compinit

[[ -d "$HOME/code/flutter/bin" ]] && export PATH="$HOME/code/flutter/bin:$PATH"

# >>> conda initialize >>>
# !! Contents within this block are managed by 'conda init' !!
if [[ -x "$HOME/miniconda3/bin/conda" ]]; then
  __conda_setup="$("$HOME/miniconda3/bin/conda" shell.zsh hook 2> /dev/null)"
  if [ $? -eq 0 ]; then
    eval "$__conda_setup"
  else
    if [ -f "$HOME/miniconda3/etc/profile.d/conda.sh" ]; then
      . "$HOME/miniconda3/etc/profile.d/conda.sh"
    else
      export PATH="$HOME/miniconda3/bin:$PATH"
    fi
  fi
  unset __conda_setup
fi
# <<< conda initialize <<<

if JAVA_HOME="$(/usr/libexec/java_home 2>/dev/null)"; then
  export JAVA_HOME
fi

# Claude Code / OpenRouter (secrets in ~/.secrets.zsh, not git)
# Load local secrets: cp dotfiles/.secrets.zsh.example ~/.secrets.zsh
[[ -f ~/.secrets.zsh ]] && source ~/.secrets.zsh

# pnpm
export PNPM_HOME="${PNPM_HOME:-$HOME/Library/pnpm}"
case ":$PATH:" in
  *":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end

# gitstatus needs a real TTY; skip p10k during Cursor/IDE zsh-env capture
if _zsh_terminal_ready; then
  _p10k_theme=""
  for _p10k_theme in \
    /opt/homebrew/share/powerlevel10k/powerlevel10k.zsh-theme \
    /usr/local/share/powerlevel10k/powerlevel10k.zsh-theme
  do
    if [[ -r "$_p10k_theme" ]]; then
      source "$_p10k_theme"
      [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
      break
    fi
  done
  unset _p10k_theme
fi

[[ -f "$_zsh_config/10-anifetch.zsh" ]] && source "$_zsh_config/10-anifetch.zsh"
_zsh_run_anifetch

# bun completions
[[ -s "$HOME/.bun/_bun" ]] && source "$HOME/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

# opencode
[[ -d "$HOME/.opencode/bin" ]] && export PATH="$HOME/.opencode/bin:$PATH"
export EDITOR=nvim

#zoxide setup
if command -v zoxide >/dev/null 2>&1; then
  eval "$(zoxide init zsh)"
fi
