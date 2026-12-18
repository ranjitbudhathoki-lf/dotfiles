-- Editor options.
local o = vim.opt

o.number = true
o.relativenumber = true
o.signcolumn = "yes"
o.cursorline = true
o.scrolloff = 8
o.sidescrolloff = 8
o.undofile = true
o.clipboard = "unnamedplus"
o.ignorecase = true
o.smartcase = true
o.splitright = true
o.splitbelow = true
o.splitkeep = "screen"
o.fillchars = { eob = " ", fold = " ", diff = " " }
o.winborder = "single" -- plain single borders on every float
o.showtabline = 0 -- no tab bar
o.termguicolors = true
o.mouse = "a"
o.expandtab = true
o.shiftwidth = 2
o.tabstop = 2
o.smartindent = true
o.wrap = false
o.linebreak = true
o.updatetime = 300 -- CursorHold (status line refresh, LSP highlights)
o.timeoutlen = 400
o.confirm = true
o.pumheight = 12
o.shortmess:append({ I = true, c = true, W = true })
o.completeopt = "menu,menuone,noselect"
o.inccommand = "nosplit"
o.virtualedit = "block"
o.list = true
o.listchars = { tab = "  ", trail = "·", nbsp = "␣" }
o.foldlevel = 99
o.foldmethod = "indent"
o.jumpoptions = "view"
o.smoothscroll = true
o.title = false

-- One status line. Inside tmux, the tmux status line shows it (lua/next/status.lua).
if vim.env.TMUX then
  o.laststatus = 0
  o.ruler = false
  o.showmode = false
  -- Horizontal splits still draw a status line between the windows.
else
  o.laststatus = 3
  o.showmode = false
end

-- Folded code: the first line, then "··· 12 lines".
function _G.NextFoldText()
  local first = vim.fn.getline(vim.v.foldstart):gsub("\t", string.rep(" ", vim.bo.tabstop))
  return first .. "  ··· " .. (vim.v.foldend - vim.v.foldstart) .. " lines"
end
o.foldtext = "v:lua.NextFoldText()"

vim.g.autoformat = true -- format on save (as in the classic LazyVim config); <leader>uf toggles

-- No remote plugin providers (the Python one alone costs 1.5 s on the first Python file).
vim.g.loaded_python3_provider = 0
vim.g.loaded_perl_provider = 0
vim.g.loaded_ruby_provider = 0
vim.g.loaded_node_provider = 0

-- Built-in plugins that are not needed.
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- Diagnostics: signs and underline everywhere, the message text only on the cursor line.
vim.diagnostic.config({
  severity_sort = true,
  underline = true,
  update_in_insert = false,
  virtual_text = { current_line = true, spacing = 2, prefix = "" },
  float = { border = "single", source = "if_many" },
  signs = {
    text = {
      [vim.diagnostic.severity.ERROR] = "✘",
      [vim.diagnostic.severity.WARN] = "▲",
      [vim.diagnostic.severity.INFO] = "●",
      [vim.diagnostic.severity.HINT] = "·",
    },
  },
})
