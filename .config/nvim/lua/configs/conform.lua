local ft = {
  lua = { "stylua" },
}

if vim.fn.executable "swiftformat" == 1 then
  ft.swift = { "swiftformat" }
end

if vim.fn.executable "rustfmt" == 1 then
  ft.rust = { "rustfmt" }
end

return {
  formatters_by_ft = ft,
  -- Filetype entries can set lsp_format themselves. Fallback covers the rest.
  default_format_opts = {
    lsp_format = "fallback",
  },
}
