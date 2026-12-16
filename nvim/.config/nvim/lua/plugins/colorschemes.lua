-- Colorschemes. The shared theme system picks one (lua/ui/theme.lua):
-- run "theme" in the shell, Ctrl-s T in tmux, or <leader>uC here.
-- Custom groups (review, Lane Inbox, panel): lua/ui/colors.lua, set after every load.
local italic = { comments = { italic = true }, keywords = { italic = true } }
return {
  { "LazyVim/LazyVim", opts = { colorscheme = function() require("ui.theme").setup() end } },

  { "folke/tokyonight.nvim", lazy = true, opts = { style = "night", styles = italic, dim_inactive = true } },

  {
    "catppuccin/nvim",
    name = "catppuccin",
    lazy = true,
    opts = {
      flavour = "mocha",
      term_colors = true,
      float = { transparent = false, solid = false },
      dim_inactive = { enabled = true, shade = "dark", percentage = 0.12 },
      styles = { comments = { "italic" }, keywords = { "italic" }, conditionals = { "italic" } },
      integrations = {
        blink_cmp = true,
        diffview = true,
        dropbar = { enabled = true, color_mode = true },
        rainbow_delimiters = true,
        treesitter_context = true,
      },
    },
  },

  { "rebelot/kanagawa.nvim", lazy = true, opts = { theme = "wave", dimInactive = true } },
  { "rose-pine/neovim", name = "rose-pine", lazy = true, opts = { variant = "auto", dark_variant = "moon", dim_inactive_windows = true } },
  {
    "sainnhe/everforest",
    lazy = true,
    init = function()
      vim.g.everforest_background = "hard"
      vim.g.everforest_enable_italic = 1
      vim.g.everforest_dim_inactive_windows = 1
      vim.g.everforest_better_performance = 1
    end,
  },
  {
    "sainnhe/gruvbox-material",
    lazy = true,
    init = function()
      vim.g.gruvbox_material_background = "medium"
      vim.g.gruvbox_material_foreground = "material"
      vim.g.gruvbox_material_enable_italic = 1
      vim.g.gruvbox_material_dim_inactive_windows = 1
      vim.g.gruvbox_material_better_performance = 1
    end,
  },
  { "gbprod/nord.nvim", lazy = true, opts = { styles = { comments = { italic = true } } } },
}
