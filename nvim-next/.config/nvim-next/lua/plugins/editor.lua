-- Editor plugins: snacks.nvim (pickers, input, notifications, terminal, lazygit),
-- oil.nvim, which-key, vim-tmux-navigator.

local function is_dir_arg()
  local a = vim.fn.argv(0)
  return type(a) == "string" and a ~= "" and vim.fn.isdirectory(a) == 1
end

-- Tool folders that no picker should list.
local HEAVY_DIRS = {
  ".git", "__pycache__", ".pytest_cache", ".mypy_cache", ".ruff_cache", ".venv", "venv",
  "node_modules", "dist", "coverage", "*.egg-info", "*.pyc", ".DS_Store",
}

return {
  {
    "folke/snacks.nvim",
    lazy = false,
    priority = 1000,
    opts = {
      bigfile = { enabled = true },
      input = { enabled = true },
      notifier = { enabled = true, top_down = false, timeout = 3000, style = "compact" },
      quickfile = { enabled = false },
      picker = {
        enabled = true,
        ui_select = true,
        layout = { preset = "next" },
        layouts = {
          -- A centered float: input on top, list, preview on the right. Single borders.
          next = {
            layout = {
              box = "horizontal",
              backdrop = false,
              border = "none",
              width = 0.84,
              height = 0.8,
              {
                box = "vertical",
                border = "single",
                title = "{title} {live} {flags}",
                { win = "input", height = 1, border = "bottom" },
                { win = "list", border = "none" },
              },
              { win = "preview", title = "{preview}", border = "single", width = 0.55 },
            },
          },
          -- The same without the preview (buffers, small lists).
          next_small = {
            layout = {
              backdrop = false,
              width = 0.5,
              min_width = 70,
              height = 0.5,
              box = "vertical",
              border = "single",
              title = "{title} {live} {flags}",
              { win = "input", height = 1, border = "bottom" },
              { win = "list", border = "none" },
            },
          },
        },
        formatters = { file = { filename_first = true, truncate = 80 } },
        -- The new look uses almost no icons: plain arrows for folders, nothing for files.
        icons = { files = { enabled = true, dir = "▸ ", dir_open = "▾ ", file = "  " } },
        sources = {
          files = { hidden = true, ignored = false, exclude = HEAVY_DIRS },
          grep = { hidden = true, exclude = HEAVY_DIRS },
          buffers = { layout = { preset = "next_small" } },
          select = { layout = { preset = "select" } },
        },
        win = {
          input = { keys = { ["<C-h>"] = false, ["<C-l>"] = false } },
        },
      },
      styles = {
        notification = { border = "single" },
        notification_history = { border = "single" },
        input = { border = "single" },
        lazygit = { border = "single" },
        terminal = { border = "single" },
        float = { border = "single" },
        blame_line = { border = "single" },
      },
      lazygit = { configure = true },
      terminal = { enabled = true },
    },
  },

  {
    "stevearc/oil.nvim",
    -- Load at once only when Neovim opens a folder ("nvim ."). Else on "-".
    lazy = not is_dir_arg(),
    cmd = "Oil",
    keys = { { "-", "<cmd>Oil<cr>", desc = "Oil: this folder as text" } },
    opts = {
      default_file_explorer = true,
      columns = {},
      skip_confirm_for_simple_edits = true,
      view_options = { show_hidden = true },
      float = { border = "single" },
      confirmation = { border = "single" },
      progress = { border = "single" },
      keymaps = {
        -- These keys belong to vim-tmux-navigator.
        ["<C-h>"] = false,
        ["<C-l>"] = false,
        ["<C-r>"] = "actions.refresh",
        ["q"] = { "actions.close", mode = "n" },
      },
    },
  },

  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {
      preset = "helix",
      delay = 300,
      -- Plain text key names (no Nerd Font icons).
      icons = {
        mappings = false, rules = false, group = "", separator = "→",
        keys = {
          Up = "Up ", Down = "Down ", Left = "Left ", Right = "Right ", C = "C-", M = "M-", D = "D-", S = "S-",
          CR = "Enter ", Esc = "Esc ", ScrollWheelDown = "WheelDown ", ScrollWheelUp = "WheelUp ", NL = "Enter ",
          BS = "BS ", Space = "Space ", Tab = "Tab ",
          F1 = "F1", F2 = "F2", F3 = "F3", F4 = "F4", F5 = "F5", F6 = "F6",
          F7 = "F7", F8 = "F8", F9 = "F9", F10 = "F10", F11 = "F11", F12 = "F12",
        },
      },
      win = { border = "single" },
      spec = {
        { "<leader>b", group = "buffer" },
        { "<leader>c", group = "code" },
        { "<leader>g", group = "git" },
        { "<leader>r", group = "review" },
        { "<leader>u", group = "ui / theme" },
        { "<leader>q", group = "quit" },
        { "gr", group = "lsp" },
      },
    },
  },

  {
    "christoomey/vim-tmux-navigator",
    cmd = { "TmuxNavigateLeft", "TmuxNavigateDown", "TmuxNavigateUp", "TmuxNavigateRight" },
    init = function() vim.g.tmux_navigator_no_mappings = 1 end,
    keys = {
      { "<C-h>", "<cmd>TmuxNavigateLeft<cr>", desc = "Window / pane left" },
      { "<C-j>", "<cmd>TmuxNavigateDown<cr>", desc = "Window / pane down" },
      { "<C-k>", "<cmd>TmuxNavigateUp<cr>", desc = "Window / pane up" },
      { "<C-l>", "<cmd>TmuxNavigateRight<cr>", desc = "Window / pane right" },
    },
  },
}
