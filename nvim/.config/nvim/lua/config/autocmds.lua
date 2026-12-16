-- Autocmds are automatically loaded on the VeryLazy event
-- Default autocmds that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/autocmds.lua
--
-- Add any additional autocmds here
-- with `vim.api.nvim_create_autocmd`
--
-- Or remove existing autocmds by their group name (which is prefixed with `lazyvim_` for the defaults)
-- e.g. vim.api.nvim_del_augroup_by_name("lazyvim_wrap_spell")

-- Cursorline only in the active split, so you see at once which split has focus.
-- Windows that set cursorline themselves (file lists, pickers) are not changed.
vim.api.nvim_create_autocmd({ "WinEnter", "BufWinEnter" }, {
  group = vim.api.nvim_create_augroup("active_cursorline", { clear = true }),
  callback = function()
    if vim.w.auto_cursorline ~= false and vim.bo.buftype == "" then vim.wo.cursorline = true end
  end,
})
vim.api.nvim_create_autocmd("WinLeave", {
  group = "active_cursorline",
  callback = function()
    if vim.bo.buftype == "" and not vim.wo.diff then vim.wo.cursorline = false end
  end,
})

-- Preview tabs and the tab limit (VS Code style). See lua/ui/tabs.lua.
require("ui.tabs").setup()
