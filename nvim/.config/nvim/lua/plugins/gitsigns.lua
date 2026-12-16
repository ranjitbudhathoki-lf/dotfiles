-- Git signs in the gutter. The blame text at the end of the line is off by default,
-- because it adds noise on every line. <leader>gb turns it on and off.
return {
  "lewis6991/gitsigns.nvim",
  opts = {
    current_line_blame = false,
    current_line_blame_opts = { delay = 300, virt_text_pos = "eol" },
  },
  keys = {
    { "<leader>gb", function() require("gitsigns").toggle_current_line_blame() end, desc = "Toggle line blame" },
  },
}
