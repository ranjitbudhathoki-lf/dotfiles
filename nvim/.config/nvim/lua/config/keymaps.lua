-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
--
vim.keymap.set("n", "<leader>gd", "<cmd>DiffviewOpen<cr>", { desc = "Diff View" })

vim.keymap.set("n", "<leader>fF", function()
  Snacks.picker.files({ hidden = true, no_ignore = true, follow = true })
end, { desc = "Find Files (hidden)" })

-- Bottom panel with tabs: TERMINAL · PROBLEMS · TESTS · OUTPUT (lua/ui/panel.lua).
-- Set here, after LazyVim's own <C-/> terminal key, so this one wins.
require("ui.panel").setup()

-- One theme for Ghostty, tmux, the prompt, and Neovim (lua/ui/theme.lua).
vim.keymap.set("n", "<leader>uC", function() require("ui.theme").pick() end, { desc = "Theme (all apps)" })
vim.keymap.set("n", "<leader>ub", function() vim.fn.jobstart({ "theme", "toggle" }) end, { desc = "Light / dark theme (all apps)" })
