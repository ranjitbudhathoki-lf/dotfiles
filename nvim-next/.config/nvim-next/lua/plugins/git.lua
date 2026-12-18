-- Git signs in the gutter. The blame text at the end of the line is off by default.
-- Branch name and change counts feed the status line (lua/next/status.lua).
return {
  "lewis6991/gitsigns.nvim",
  event = "VeryLazy",
  opts = {
    current_line_blame = false,
    current_line_blame_opts = { delay = 300, virt_text_pos = "eol" },
    preview_config = { border = "single" },
    on_attach = function(buf)
      local gs = require("gitsigns")
      local function map(mode, l, r, desc) vim.keymap.set(mode, l, r, { buffer = buf, desc = desc }) end
      map("n", "]h", function() gs.nav_hunk("next") end, "Next hunk")
      map("n", "[h", function() gs.nav_hunk("prev") end, "Previous hunk")
      map("n", "<leader>gp", gs.preview_hunk, "Preview hunk")
      map("n", "<leader>gr", gs.reset_hunk, "Reset hunk")
      map("n", "<leader>gB", function() gs.blame_line({ full = true }) end, "Blame line")
    end,
  },
  keys = {
    { "<leader>gb", function() require("gitsigns").toggle_current_line_blame() end, desc = "Toggle line blame" },
  },
}
