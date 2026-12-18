-- Global keys. Plugin keys that load a plugin live in lua/plugins/*.lua.
local map = vim.keymap.set

-- Find: all in centered floats (snacks.nvim picker).
map("n", "<leader><leader>", function() Snacks.picker.files() end, { desc = "Find file" })
map("n", "<leader>,", function() Snacks.picker.buffers({ current = false }) end, { desc = "Open buffers (recent first)" })
map("n", "<leader>/", function() Snacks.picker.grep() end, { desc = "Grep" })
map("n", "<leader>e", function() require("next.tree").open() end, { desc = "File tree (float)" })
map("n", "<leader>s", function() Snacks.picker.pickers() end, { desc = "All pickers" })
map("n", "<leader>'", function() Snacks.picker.resume() end, { desc = "Resume last picker" })
map("n", "<leader>?", function() Snacks.picker.keymaps() end, { desc = "Search keys" })

-- Pins.
map("n", "<leader>p", function() require("next.pins").toggle() end, { desc = "Pin / unpin file" })
map("n", "<leader>P", function() require("next.pins").show() end, { desc = "Show pins" })
for i = 1, 4 do
  map("n", "<leader>" .. i, function() require("next.pins").jump(i) end, { desc = "Pinned file " .. i })
end

-- Buffers.
map("n", "<leader>bd", function() Snacks.bufdelete() end, { desc = "Delete buffer (keep window)" })
map("n", "<leader>bo", function() Snacks.bufdelete.other() end, { desc = "Delete other buffers" })

-- Agent pane.
map("n", "<leader>a", function() require("next.agent").toggle() end, { desc = "Agent pane (Claude)" })

-- Review (Lane tasks). Keys inside a review: lua/plugins/review.lua.
map("n", "<leader>R", function() require("next.lane").pick() end, { desc = "Review a Lane task" })
map("n", "<leader>gR", function() require("next.lane").pick() end, { desc = "Review a Lane task" })

-- Git.
if vim.fn.executable("lazygit") == 1 then
  map("n", "<leader>gg", function() Snacks.lazygit() end, { desc = "Lazygit" })
end
map("n", "<leader>gl", function() Snacks.picker.git_log_file() end, { desc = "Git log of this file" })
map("n", "<leader>gs", function() Snacks.picker.git_status() end, { desc = "Git status" })

-- UI / theme.
map("n", "<leader>uC", function() require("next.theme").pick() end, { desc = "Theme picker (all apps)" })
map("n", "<leader>ub", function() vim.fn.jobstart({ "theme", "toggle" }) end, { desc = "Light / dark theme (all apps)" })
map("n", "<leader>uf", function()
  vim.g.autoformat = not vim.g.autoformat
  vim.notify("Format on save " .. (vim.g.autoformat and "on" or "off"))
end, { desc = "Toggle format on save" })
map("n", "<leader>uh", function()
  vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = 0 }), { bufnr = 0 })
end, { desc = "Toggle inlay hints" })
map("n", "<leader>uw", "<cmd>set wrap!<cr>", { desc = "Toggle wrap" })
map("n", "<leader>ur", "<cmd>set relativenumber!<cr>", { desc = "Toggle relative numbers" })
map("n", "<leader>n", function() Snacks.notifier.show_history() end, { desc = "Notification history" })

-- Code (LSP). Neovim already has K, grn (rename), gra (action), grr (references), gri.
map("n", "gd", function() Snacks.picker.lsp_definitions() end, { desc = "Go to definition" })
map("n", "gD", vim.lsp.buf.declaration, { desc = "Go to declaration" })
map("n", "gy", function() Snacks.picker.lsp_type_definitions() end, { desc = "Go to type definition" })
map("n", "<leader>cr", vim.lsp.buf.rename, { desc = "Rename symbol" })
map({ "n", "x" }, "<leader>ca", vim.lsp.buf.code_action, { desc = "Code action" })
map({ "n", "x" }, "<leader>cf", function() require("conform").format({ lsp_format = "fallback" }) end, { desc = "Format" })
map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line diagnostics" })
map("n", "<leader>cs", function() Snacks.picker.lsp_symbols() end, { desc = "Symbols in file" })
map("n", "<leader>cx", function() Snacks.picker.diagnostics_buffer() end, { desc = "Problems in file" })
map("n", "<leader>cX", function() Snacks.picker.diagnostics() end, { desc = "Problems (all)" })

-- Editing comfort.
map("n", "<Esc>", "<cmd>nohlsearch<cr><Esc>", { desc = "Clear search highlight" })
map("n", "<C-s>", "<cmd>write<cr>", { desc = "Save" })
map({ "i", "x" }, "<C-s>", "<Esc><cmd>write<cr>", { desc = "Save" })
map("x", "<", "<gv")
map("x", ">", ">gv")
map("n", "<leader>qq", "<cmd>qa<cr>", { desc = "Quit all" })
map("t", "<C-q>", "<C-\\><C-n>", { desc = "Terminal: normal mode" })
