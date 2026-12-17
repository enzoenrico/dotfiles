if [ -f "$HOME/.local/bin/env" ]; then
  . "$HOME/.local/bin/env"
fi
if [ -f "$HOME/.deno/env" ]; then
  . "$HOME/.deno/env"
fi
export NVM_DIR="$HOME/.nvm"
if [ -s "$NVM_DIR/nvm.sh" ]; then
  . "$NVM_DIR/nvm.sh"
fi
if [ -f "$HOME/.cargo/env" ]; then
  . "$HOME/.cargo/env"
fi

export PATH="$HOME/.local/bin:$PATH"
