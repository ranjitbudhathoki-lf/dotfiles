-- nvim-next: a small Neovim for reading and editing code, and for reviewing Lane tasks.
-- Run it with: NVIM_APPNAME=nvim-next nvim
--
-- Layout
--   One editor window. No tab bar, no start screen, no sidebar.
--   Top:    winbar path line  "frontend / src / pages / EvaluationPage.tsx ●"
--   Bottom: in tmux, no Neovim status line: the status goes to the tmux pane
--           option @nvim_status (lua/next/status.lua). Outside tmux: one global status line.
--   Find, grep, buffers and the file tree open as centered floats (snacks.nvim).
--   Theme: colors/palette.lua, made from the shared theme file (lua/next/theme.lua).
--
-- Keys (leader = Space)
--   <leader><leader> find file        <leader>,  open buffers      <leader>/  grep
--   <leader>e   file tree (float)     -          oil: this folder as text
--   <leader>p   pin / unpin file      <leader>1..4  pinned files   <leader>P  show pins
--   <leader>bd  delete buffer (keep window)
--   <leader>a   agent pane (tmux pane on the right, runs claude)
--   C-h/j/k/l   move between Neovim windows and tmux panes
--   <leader>R   review a Lane task (picker)   <leader>gR  the same
--   :LaneReview review the Lane task of this folder (no picker)
--   <leader>L   Lane Inbox            <leader>rt Lane tasks sidebar
--   <leader>r*  review keys inside a review (lua/plugins/review.lua)
--   <leader>gg  lazygit               <leader>gb line blame     <leader>gd diff view
--   <leader>uC  theme picker          <leader>ub light / dark   <leader>uf format on save
--   gd / gy / K / grn / gra / grr      LSP (definition, type, hover, rename, action, references)

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- Language servers and formatters come from the classic config's Mason folder (no Mason here).
local mason_bin = vim.env.HOME .. "/.local/share/nvim/mason/bin"
if not (vim.env.PATH or ""):find(mason_bin, 1, true) then vim.env.PATH = mason_bin .. ":" .. vim.env.PATH end

require("next.options")

-- lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not vim.uv.fs_stat(lazypath) then
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", "https://github.com/folke/lazy.nvim.git", lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({ { "Failed to clone lazy.nvim:\n", "ErrorMsg" }, { out } }, true, {})
    return
  end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  spec = { { import = "plugins" } },
  defaults = { lazy = true, version = false },
  install = { colorscheme = { "palette" } },
  checker = { enabled = false },
  change_detection = { enabled = false },
  rocks = { enabled = false },
  ui = { border = "single" },
  performance = {
    rtp = {
      -- Treesitter parsers and queries of the classic config (no recompiling).
      paths = { vim.env.HOME .. "/.local/share/nvim/site" },
      disabled_plugins = { "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin", "netrwPlugin", "rplugin" },
    },
  },
})

require("next.theme").setup()
require("next.keymaps")
require("next.autocmds")
require("next.winbar").setup()
require("next.status").setup()
require("next.lane").setup()
