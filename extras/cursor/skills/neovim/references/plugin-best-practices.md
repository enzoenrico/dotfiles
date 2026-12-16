# Neovim Lua plugin best practices

Distilled from [lumen-oss/nvim-best-practices](https://github.com/lumen-oss/nvim-best-practices) (CC0). See also `:h lua-plugin` in Neovim nightly and [ColinKennedy's plugin template](https://github.com/ColinKennedy/nvim-best-practices-plugin-template).

---

## Type safety

**DON'T** ship plugins without static checks — runtime surprises hit users first.

**DO** use [LuaCATS annotations](https://luals.github.io/wiki/annotations/) with [lua-language-server](https://github.com/LuaLS/lua-language-server) in CI.

- Annotate public APIs, config tables, and command callbacks.
- Use `lazydev.nvim` or project `.luarc.json` with `"runtime.version": "Lua 5.1"`.
- Further reading: `:h lua-intro`, [LuaCATS docs](https://luals.github.io/wiki/annotations/)

---

## User commands

**DON'T** register one top-level command per action (`:PluginInstall`, `:PluginPrune`, …). Pollutes completion and confuses users.

**DO** group actions under scoped subcommands with completions:

```lua
-- :Plugin install foo  |  :Plugin update
vim.api.nvim_create_user_command("Plugin", dispatch_subcommand, {
  nargs = "+",
  complete = complete_subcommand_or_args,
})
```

- Implement subcommand table: `{ impl = fun, complete? = fun }`.
- For heavy boilerplate, consider [`mega.cmdparse`](https://github.com/ColinKennedy/mega.cmdparse).
- See `:h lua-guide-commands-create`.

---

## Keymaps

**DON'T** auto-create many global keymaps or a custom keymap DSL inside `setup()`.

- Conflicts with user mappings.
- DSLs are inconsistent across plugins and break when the plugin is disabled.
- Neovim already has a standard API.

**DO** expose `<Plug>` mappings; let users bind them:

```lua
-- In plugin
vim.keymap.set("n", "<Plug>(MyPluginAction)", function() ... end)

-- In user config (safe even if plugin disabled)
vim.keymap.set("n", "<leader>x", "<Plug>(MyPluginAction)")
```

- Buffer-local `<Plug>` maps are fine for filetype-specific or float-window behavior.
- Use `hasmapto()` before creating optional defaults.
- Expose a Lua API or user commands when one function needs a large options table.

---

## Initialization

**DON'T** require `setup()` before the plugin works. Avoid mixing init logic into `setup()`.

**DO** separate configuration from initialization:

- `setup(opts)` or `vim.g.my_plugin` only merges/validates config.
- Initialize in `plugin/*.lua` or `ftplugin/*.lua` via runtimepath (`:h runtimepath`).
- Plugin should work out of the box with sensible defaults.

Rare exceptions for mandatory `setup`: Neovim ≤0.6, monorepo bundles, or forced integration APIs.

---

## Lazy loading

**DON'T** rely on plugin managers to lazy-load your plugin. Don't eagerly `require` heavy modules at startup.

**DO** lazy-load inside your plugin:

```lua
-- plugin/myplugin.lua — small entry; defer heavy work
vim.api.nvim_create_user_command("MyCommand", function()
  require("myplugin").run()
end, {})

-- NOT: local m = require("myplugin") at file top
```

**Filetype-specific** — use `ftplugin/{filetype}.lua`:

```lua
if vim.g.loaded_my_ftplugin then return end
vim.g.loaded_my_ftplugin = true

local bufnr = vim.api.nvim_get_current_buf()
vim.keymap.set("n", "<Plug>(MyFtAction)", fn, { buffer = bufnr })
```

- `vim.g.loaded_*` prevents double init and lets users skip loading.
- Plugin-manager lazy commands add overhead even when your plugin already defers correctly.
- Vimscript equivalent: `:h autoload`.

---

## Configuration

**DO** type config with LuaCATS; merge defaults with user overrides.

**Pattern — optional public fields vs internal defaults:**

```lua
-- config/meta.lua — user-facing (fields optional with ?)
---@class myplugin.Config
---@field strategy? "random" | "periodic"
---@type myplugin.Config | fun():myplugin.Config | nil
vim.g.my_plugin = vim.g.my_plugin

-- config/init.lua — internal merged config
local default = { strategy = "random" }
local user = type(vim.g.my_plugin) == "function" and vim.g.my_plugin() or vim.g.my_plugin
local config = vim.tbl_deep_extend("force", default, user or {})
```

Alternative: `---@class (partial) myplugin.Opts` to reduce duplicate type definitions.

**DO** validate after merge:

```lua
local function validate_path(path, tbl)
  local ok, err = pcall(vim.validate, tbl)
  return ok, err and (path .. "." .. err) or nil
end

-- Example: validate_path("vim.g.my_plugin", {
--   strategy = { config.strategy, "string" },
-- })
```

- Unknown keys: warn in health check to avoid startup overhead.
- Prefer `vim.g` / `vim.b` over setup-only tables so missing plugins don't error in user config.

---

## Health checks

**DO** provide `lua/{plugin}/health.lua` (`:h health-dev`).

Check:

- Config validity
- Initialization state
- Lua dependencies (other plugins)
- External binaries

Include a minimal repro config snippet for issue reports.

---

## Versioning and releases

**DON'T** use [0ver](https://0ver.org/) or skip versioning.

**DO** use [SemVer](https://semver.org/); deprecate with `vim.deprecate()` or `---@deprecated` before breaking changes.

- Publish to [LuaRocks](https://luarocks.org) when appropriate.
- Automate releases (e.g. `luarocks-tag-release`, `release-please`).

---

## Documentation

**DO** ship real vimdoc (`doc/{plugin}.txt`) so `:h myplugin` works.

**DON'T** dump raw generated API dumps into `doc/` without curation.

- Tools: [panvimdoc](https://github.com/kdheepak/panvimdoc), [vimCATS](https://github.com/mrcjkb/vimcats).
- Structure docs per [Diátaxis](https://diataxis.fr/) (tutorial, how-to, reference, explanation).

---

## Testing

**DON'T** default to plenary.nvim for new plugins — functionality is upstreaming to Neovim.

**DO** use [busted](https://github.com/lunarmodules/busted) with LuaRocks and `nvim -l` / `nlua`:

- Familiar rspec-style API, pinned deps, reproducible CI.
- Templates: [nvim-lua-plugin-template](https://github.com/nvim-lua/nvim-lua-plugin-template).
- CI: [nvim-busted-action](https://github.com/marketplace/actions/nvim-busted-action).

---

## Lua compatibility

**DON'T** use LuaJIT-only modules without documenting the requirement.

**DO** target the Lua 5.1 API Neovim documents (`:h lua-luajit`). Some builds ship plain Lua 5.1.

- Gate LuaJIT features: `if jit then ... end`
- `.luarc.json`: `"runtime.version": "Lua 5.1"`
- Prefer `mlua`/C wrappers over `ffi` when you need native code portably.

---

## Integrating with other plugins

**DO** consider optional integrations (telescope extensions, lualine components, etc.).

**DO** expose a stable public API for third parties if you won't maintain adapter compatibility.

---

## Quick review checklist

When reviewing or writing a plugin:

- [ ] LuaCATS on config and public API; typecheck in CI
- [ ] Subcommands under one `:Plugin` command, not many `:PluginFoo` commands
- [ ] `<Plug>` mappings; no mandatory global keymaps or keymap DSL
- [ ] Works without calling `setup()`; `setup` only configures
- [ ] Heavy modules loaded inside commands/autocmds/ftplugin, not at require time
- [ ] `vim.g.loaded_*` guard in ftplugin init
- [ ] Config merged, validated, optional fields typed for users
- [ ] `health.lua` covers config, deps, binaries
- [ ] SemVer + `vim.deprecate()` for breaking paths
- [ ] Curated vimdoc in `doc/`
- [ ] Tests via busted/luarocks where feasible
- [ ] Lua 5.1–compatible unless LuaJIT documented

---

## Further reading

- [nvim-best-practices (full guide)](https://github.com/lumen-oss/nvim-best-practices)
- [Why mandatory setup is an anti-pattern](https://mrcjkb.dev/posts/2023-08-22-setup.html)
- [Testing with luarocks & busted](https://mrcjkb.dev/posts/2023-06-06-luarocks-test.html)
- [busted interop examples](https://github.com/lumen-oss/busted-interop-examples)
