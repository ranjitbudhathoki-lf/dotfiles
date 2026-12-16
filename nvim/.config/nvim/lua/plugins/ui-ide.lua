-- UI style: "IDE". Colors: the shared theme (lua/ui/theme.lua, plugins/colorschemes.lua).
-- Custom colors: lua/ui/colors.lua. Diffview look: plugins/diffview.lua and
-- lua/review/panel_render.lua. Backups of older setups: ~/.config/ui-backups/

local function pal() return require("ui.colors").palette() end
-- Tool folders that no picker or explorer should list.
local HEAVY_DIRS = {
  ".git", "__pycache__", ".pytest_cache", ".mypy_cache", ".ruff_cache", ".venv", "venv",
  "node_modules", "dist", "coverage", "*.egg-info", "*.pyc", ".DS_Store",
}

return {
  -- Buffer tabs: theme colors, a ✕ on every tab, ● for unsaved files.
  -- The tab bar hides during a review (see plugins/diffview.lua).
  {
    "akinsho/bufferline.nvim",
    opts = function(_, opts)
      opts.options = vim.tbl_deep_extend("force", opts.options or {}, {
        always_show_bufferline = true,
        -- The tab bar is always on (showtabline = 2, below), except in a review.
        -- Bufferline must not switch it back on by itself.
        auto_toggle_bufferline = false,
        separator_style = { "", "" },
        indicator = { style = "icon", icon = "▎" },
        show_buffer_close_icons = true, -- ✕ on every tab (click it, or <leader>bd)
        buffer_close_icon = "✕",
        close_icon = "✕",
        modified_icon = "●", -- unsaved files show ● in place of ✕
        diagnostics = "nvim_lsp",
        -- Only errors on a tab. Warnings stay in the right corner and the status bar.
        diagnostics_indicator = function(_, _, diag)
          return diag.error and (" " .. diag.error) or ""
        end,
        tab_size = 16,
        -- Preview tab (lua/ui/tabs.lua): italic, at the right end.
        groups = {
          items = {
            -- Normal tabs first, so the preview group comes last (right end).
            require("bufferline.groups").builtin.ungrouped,
            {
              name = "preview",
              icon = "", -- an icon (even empty) makes bufferline color the name
              highlight = { italic = true },
              matcher = function(b) return vim.b[b.id].preview_tab == true end,
              separator = { style = require("bufferline.groups").separator.none },
            },
          },
        },
        -- Right side: a command center pill (click: go to file, like the VS Code
        -- title bar search), then errors and warnings in the current file (JetBrains style).
        custom_areas = {
          right = function()
            local proj = vim.fn.fnamemodify(vim.fn.getcwd(), ":t")
            if vim.fn.strchars(proj) > 30 then proj = vim.fn.strcharpart(proj, 0, 29) .. "…" end
            local out = {
              { text = "%@v:lua.UiCommandCenter@ ⌕", link = "CommandCenterIcon" },
              { text = " " .. proj:gsub("%%", "%%%%") .. "  %X", link = "CommandCenter" },
              { text = " ", link = "TabErrors" },
            }
            local e = #vim.diagnostic.get(0, { severity = vim.diagnostic.severity.ERROR })
            local w = #vim.diagnostic.get(0, { severity = vim.diagnostic.severity.WARN })
            if e > 0 then table.insert(out, { text = " ✖ " .. e, link = "TabErrors" }) end
            if w > 0 then table.insert(out, { text = " ⚠ " .. w, link = "TabWarnings" }) end
            if #out > 0 then table.insert(out, { text = " ", link = "TabErrors" }) end
            return out
          end,
        },
      })
      vim.o.showtabline = 2
      _G.UiCommandCenter = function() Snacks.picker.smart() end
      -- A function: bufferline calls it again after every colorscheme change.
      opts.highlights = function()
        local c = pal().c
        local function bg(name) return { bg = c[name] } end
        return {
          fill = bg("mantle"),
          background = { fg = c.overlay1, bg = c.mantle },
          buffer_visible = { fg = c.subtext0, bg = c.mantle },
          buffer_selected = { fg = c.text, bg = c.base, bold = true, italic = false },
          tab = { fg = c.overlay1, bg = c.mantle },
          tab_selected = { fg = c.text, bg = c.base, bold = true },
          tab_separator = { fg = c.mantle, bg = c.mantle },
          tab_separator_selected = { fg = c.base, bg = c.base },
          tab_close = { fg = c.overlay1, bg = c.mantle },
          separator = { fg = c.mantle, bg = c.mantle },
          separator_visible = { fg = c.mantle, bg = c.mantle },
          separator_selected = { fg = c.base, bg = c.base },
          offset_separator = { fg = c.surface0, bg = c.mantle },
          indicator_visible = { fg = c.mantle, bg = c.mantle },
          indicator_selected = { fg = c.blue, bg = c.base },
          close_button = { fg = c.surface2, bg = c.mantle },
          close_button_visible = { fg = c.surface2, bg = c.mantle },
          close_button_selected = { fg = c.overlay1, bg = c.base },
          modified = { fg = c.peach, bg = c.mantle },
          modified_visible = { fg = c.peach, bg = c.mantle },
          modified_selected = { fg = c.peach, bg = c.base },
          duplicate = { fg = c.overlay0, bg = c.mantle, italic = true },
          duplicate_visible = { fg = c.overlay0, bg = c.mantle, italic = true },
          duplicate_selected = { fg = c.subtext0, bg = c.base, italic = true },
          error = { fg = c.overlay1, bg = c.mantle },
          error_visible = { fg = c.subtext0, bg = c.mantle },
          error_selected = { fg = c.text, bg = c.base, bold = true },
          error_diagnostic = { fg = c.red, bg = c.mantle },
          error_diagnostic_visible = { fg = c.red, bg = c.mantle },
          error_diagnostic_selected = { fg = c.red, bg = c.base },
          trunc_marker = { fg = c.overlay1, bg = c.mantle },
        }
      end
    end,
  },

  -- Status bar: short, like Zed.
  -- Left: mode, branch, errors/warnings, file. Right: language servers, line.
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      -- The theme table is built from the current theme. lua/ui/theme.lua calls
      -- this again after a theme change. Component colors below are functions.
      local function c() return pal().c end
      require("ui.theme").lualine_theme = function()
        local P = pal()
        local k = P.c
        local b = { fg = P.dim, bg = P.chrome }
        local function mode(color) return { a = { fg = k.crust, bg = color, gui = "bold" }, b = b, c = b, x = b, y = b, z = b } end
        return {
          normal = mode(k.blue),
          insert = mode(k.green),
          visual = mode(k.mauve),
          replace = mode(k.red),
          command = mode(k.peach),
          terminal = mode(k.green),
          inactive = { a = b, b = b, c = b },
        }
      end
      opts.options.theme = require("ui.theme").lualine_theme()
      opts.options.section_separators = { left = "", right = "" }
      opts.options.component_separators = { left = "", right = "" }
      opts.sections.lualine_a = { { "mode", fmt = function(s) return s:sub(1, 1) end } }

      -- File name. Diffview buffers get a short name, not "diffview:///…".
      local pretty = LazyVim.lualine.pretty_path()
      local cs = opts.sections.lualine_c
      for i, comp in ipairs(cs) do
        local prev = cs[i - 1]
        if type(prev) == "table" and prev[1] == "filetype" and type(comp) == "table" and type(comp[1]) == "function" then
          cs[i] = {
            function(self)
              local name = vim.api.nvim_buf_get_name(0)
              if name:match("^diffview://") then
                if name:match("DiffviewFilePanel$") then return "Review" end
                local p = name:match("^diffview://.-/%x%x%x%x%x%x%x+/(.+)$")
                return p and ("OLD · " .. vim.fn.fnamemodify(p, ":t")) or ""
              end
              return pretty(self)
            end,
            color = function() return { fg = c().text } end,
          }
        end
      end
      table.remove(cs, 1) -- root folder name; tmux shows the project already
      -- Click the error counts to open the Problems list.
      for _, comp in ipairs(cs) do
        if type(comp) == "table" and comp[1] == "diagnostics" then
          comp.on_click = function() vim.cmd("Trouble diagnostics toggle") end
        end
      end

      -- In a review with the file list closed: "REVIEW 12/40 read · ✎ 3".
      -- With the file list open, the list shows this already.
      table.insert(opts.sections.lualine_b, 1, {
        function() return require("review.core").status() end,
        cond = function()
          if package.loaded["review.core"] == nil then return false end
          local v = require("diffview.lib").get_current_view()
          return v and v.lane and v.panel and not v.panel:is_open() and require("review.core").status() ~= "" or false
        end,
        color = function() return { fg = c().crust, bg = c().mauve, gui = "bold" } end,
      })

      -- Right side: macro recording, git changes in this file, language servers, line.
      -- Click the servers for LSP info, click "Ln" to go to a line.
      opts.sections.lualine_x = {
        {
          function() return "recording @" .. vim.fn.reg_recording() end,
          cond = function() return vim.fn.reg_recording() ~= "" end,
          color = function() return { fg = c().red, gui = "bold" } end,
        },
        {
          "diff",
          symbols = { added = "+", modified = "~", removed = "-" },
          source = function()
            local g = vim.b.gitsigns_status_dict
            if g then return { added = g.added, modified = g.changed, removed = g.removed } end
          end,
        },
        {
          on_click = function() vim.cmd("checkhealth vim.lsp") end,
          function()
            local names = {}
            for _, client in ipairs(vim.lsp.get_clients({ bufnr = 0 })) do
              if client.name ~= "copilot" then table.insert(names, client.name) end
            end
            return table.concat(names, " · ")
          end,
          color = function() return { fg = c().overlay0 } end,
        },
      }
      opts.sections.lualine_y = {
        {
          function() return "Ln " .. vim.fn.line(".") end,
          color = function() return { fg = c().subtext0 } end,
          on_click = function()
            vim.ui.input({ prompt = "Go to line: " }, function(n)
              if n and tonumber(n) then vim.api.nvim_win_set_cursor(0, { math.min(tonumber(n), vim.api.nvim_buf_line_count(0)), 0 }) end
            end)
          end,
        },
      }
      opts.sections.lualine_z = {}
    end,
  },

  -- Scrollbar on the right with marks for errors, search results, and git changes.
  {
    "lewis6991/satellite.nvim",
    event = "LazyFile",
    opts = {
      current_only = false,
      winblend = 0,
      excluded_filetypes = { "DiffviewFiles", "snacks_dashboard", "snacks_picker_list", "neo-tree", "lazy", "mason" },
      handlers = {
        cursor = { enable = false },
        marks = { enable = false },
        quickfix = { enable = false },
      },
    },
  },

  -- Breadcrumbs in the winbar: app › routers › interviews.py › function.
  {
    "Bekaboo/dropbar.nvim",
    event = "LazyFile",
    opts = {
      bar = {
        -- Normal file windows only. Not in Diffview, diff mode, or floating windows,
        -- so the Diffview "OLD / NEW" bars stay.
        enable = function(buf, win)
          if not (vim.api.nvim_buf_is_valid(buf) and vim.api.nvim_win_is_valid(win)) then return false end
          if vim.fn.win_gettype(win) ~= "" or vim.wo[win].diff then return false end
          if vim.api.nvim_win_get_width(win) < 60 then return false end -- too narrow
          local name = vim.api.nvim_buf_get_name(buf)
          return vim.bo[buf].buftype == "" and name ~= "" and not name:match("^diffview://")
        end,
      },
    },
    keys = {
      { "<leader>;", function() require("dropbar.api").pick() end, desc = "Breadcrumbs: pick" },
    },
  },

  -- Errors: a small pill at the end of the cursor line only (not on every line).
  {
    "rachartier/tiny-inline-diagnostic.nvim",
    event = "VeryLazy",
    priority = 1000,
    opts = {
      preset = "modern",
      -- A long error shows all its lines when the cursor is on it.
      options = { multilines = { enabled = true, always_show = false } },
    },
  },
  {
    "neovim/nvim-lspconfig",
    opts = {
      diagnostics = { virtual_text = false },
      -- Inlay hints (parameter names, types) are on; <leader>uh turns them off.
      inlay_hints = { enabled = true },
      -- Reference counts above functions. Only vtsls (TypeScript) sends them.
      codelens = { enabled = true },
      servers = {
        vtsls = {
          settings = {
            typescript = {
              referencesCodeLens = { enabled = true, showOnAllFunctions = false },
              implementationsCodeLens = { enabled = true },
            },
            javascript = { referencesCodeLens = { enabled = true, showOnAllFunctions = false } },
          },
        },
        -- Use the project's .venv, so imports like fastapi resolve.
        -- A Lane worktree without its own .venv uses the main checkout's .venv.
        pyright = {
          before_init = function(_, config)
            local root = config.root_dir or vim.fn.getcwd()
            local venv_python = root .. "/.venv/bin/python"
            if vim.fn.executable(venv_python) ~= 1 then
              local common = vim.fn.systemlist({ "git", "-C", root, "rev-parse", "--path-format=absolute", "--git-common-dir" })[1]
              if vim.v.shell_error == 0 and common then
                venv_python = vim.fn.fnamemodify(common, ":h") .. "/.venv/bin/python"
              end
            end
            if vim.fn.executable(venv_python) == 1 then
              config.settings = config.settings or {}
              config.settings.python = vim.tbl_deep_extend("force", config.settings.python or {}, { pythonPath = venv_python })
            end
          end,
        },
      },
    },
  },
  -- The Python extra adds venv-selector, which needs the "fd" tool (not installed).
  -- Pyright finds .venv by itself (see above), so it is not needed.
  { "linux-cultist/venv-selector.nvim", enabled = false },

  -- Rainbow brackets: matching ( [ { pairs get the same color.
  { "HiPhish/rainbow-delimiters.nvim", event = "LazyFile" },

  -- Start screen (IDE "Welcome" page). Two columns when the window is wide:
  --   left:  project, branch, changes, then the main keys
  --   right: Lane tasks that wait for review, recent files, git status
  {
    "folke/snacks.nvim",
    opts = function(_, opts)
      local cwd = vim.fn.getcwd()
      local project = vim.fn.fnamemodify(cwd, ":t")
      local branch = vim.trim(vim.fn.system({ "git", "-C", cwd, "branch", "--show-current" }))
      local in_git = vim.v.shell_error == 0
      if not in_git or branch == "" then branch = nil end
      local changed = in_git and #vim.fn.systemlist({ "git", "-C", cwd, "status", "--porcelain" }) or 0
      local hour = tonumber(os.date("%H"))
      local greeting = hour < 12 and "Good morning" or hour < 18 and "Good afternoon" or "Good evening"

      local function feed(keys) return function() vim.api.nvim_feedkeys(vim.keycode(keys), "m", false) end end
      local lane_list = vim.fn.expand("~/.local/bin/lane-review-count")

      opts.dashboard = opts.dashboard or {}
      opts.dashboard.width = 58
      opts.dashboard.pane_gap = 8
      -- Files: "routes.tsx  src/app/router" (name first, folder dim), not a cut-down full path.
      opts.dashboard.formats = vim.tbl_extend("force", opts.dashboard.formats or {}, {
        file = function(item, ctx)
          local rel = vim.fn.fnamemodify(item.file, ":~:.")
          local name = vim.fn.fnamemodify(rel, ":t")
          local dir = vim.fn.fnamemodify(rel, ":h")
          dir = dir == "." and "" or dir
          local room = ctx.width - vim.fn.strdisplaywidth(name) - 8
          if vim.fn.strdisplaywidth(dir) > room then
            dir = room > 1 and ("…" .. vim.fn.strcharpart(dir, vim.fn.strchars(dir) - room + 1)) or ""
          end
          return { { name, hl = "file" }, { "  " .. dir, hl = "dir" } }
        end,
      })
      opts.dashboard.preset = opts.dashboard.preset or {}
      opts.dashboard.preset.keys = {
        { icon = "󰚇 ", key = "i", desc = "Lane Inbox", action = function() require("review.inbox").open() end },
        { icon = " ", key = "v", desc = "Review a Lane task", action = feed("<leader>gR") },
        { icon = " ", key = "f", desc = "Find file", action = function() Snacks.picker.smart() end },
        { icon = " ", key = "r", desc = "Recent files", action = function() Snacks.picker.recent() end },
        { icon = " ", key = "g", desc = "Find text", action = function() Snacks.picker.grep() end },
        { icon = "󰙅 ", key = "e", desc = "Explorer", action = function() Snacks.explorer() end },
        { icon = "✦ ", key = "a", desc = "Claude", action = "<cmd>ClaudeCode<cr>" },
        { icon = " ", key = "s", desc = "Restore session", section = "session" },
        { icon = " ", key = "c", desc = "Config", action = function() Snacks.picker.files({ cwd = vim.fn.stdpath("config") }) end },
        { icon = "󰒲 ", key = "l", desc = "Plugins", action = "<cmd>Lazy<cr>" },
        { icon = " ", key = "q", desc = "Quit", action = "<cmd>qa<cr>" },
      }

      local status = {}
      if branch then table.insert(status, { "  " .. branch, hl = "DashBranch" }) end
      if in_git then
        table.insert(status, { changed > 0 and ("   " .. changed .. " changed") or "   clean", hl = changed > 0 and "DashChanged" or "DashClean" })
      end

      opts.dashboard.sections = {
        -- Left column.
        { text = { { greeting .. " · " .. os.date("%a %d %b"), hl = "DashDim" } }, padding = 1 },
        { text = { { project, hl = "DashTitle" } }, padding = 0 },
        { text = status, padding = 2 },
        { section = "keys", gap = 0, padding = 2 },
        { section = "startup", align = "left" },
        -- Right column.
        {
          pane = 2,
          icon = "● ",
          title = "Waiting for your review",
          section = "terminal",
          cmd = lane_list .. " --list 5",
          enabled = function() return vim.fn.executable(lane_list) == 1 end,
          height = 6,
          padding = 2,
          ttl = 60,
          indent = 2,
        },
        { pane = 2, icon = " ", title = "Recent files", section = "recent_files", cwd = true, limit = 5, indent = 2, padding = 2 },
        -- Lane repos next to this one: one key switches to the other repo.
        { pane = 2, icon = " ", title = "Projects", section = "projects", limit = 4, indent = 2, padding = 2,
          dirs = function()
            local out = {}
            for _, r in ipairs(require("review.lane").repos()) do
              if r ~= vim.fn.getcwd() then table.insert(out, r) end
            end
            return out
          end },
        {
          pane = 2,
          icon = " ",
          title = "Git status",
          section = "terminal",
          enabled = in_git,
          cmd = "out=$(git -c color.status=always status --short --renames | head -6); [ -n \"$out\" ] && echo \"$out\" || printf '\\033[32m✓\\033[0m clean\\n'",
          height = 6,
          padding = 1,
          ttl = 60,
          indent = 2,
        },
      }
    end,
  },

  -- Explorer (Snacks): VS Code sidebar. Git colors, error counts, indent guides.
  -- Command palette: one centered box at the top, like VS Code's Ctrl+P.
  {
    "folke/snacks.nvim",
    opts = {
      picker = {
        -- File name first, folder dim after it (VS Code / Zed).
        formatters = { file = { filename_first = true, truncate = "left" } },
        sources = {
          -- Clean like VS Code: no tool folders, no search box until you press "/".
          explorer = {
            layout = { preset = "sidebar", preview = false, hidden = { "input" }, layout = { width = 34 } },
            title = "EXPLORER",
            git_status = true,
            diagnostics = true,
            follow_file = true,
            exclude = HEAVY_DIRS,
            actions = {
              explorer_search = function(p) p:toggle("input", { enable = true, focus = "input" }) end,
              explorer_search_close = function(p)
                p.input:set("")
                p:toggle("input", { enable = false, focus = "list" })
              end,
            },
            win = {
              list = { keys = { ["/"] = "explorer_search" } },
              input = { keys = { ["<Esc>"] = { "explorer_search_close", mode = { "n", "i" } } } },
            },
          },
          -- snacks.lua shows gitignored files (for .env). Heavy tool folders stay out.
          files = { layout = { preset = "vscode" }, exclude = HEAVY_DIRS },
          -- Only this folder: other Lane worktrees hold copies of the same files.
          smart = { layout = { preset = "vscode" }, exclude = HEAVY_DIRS, filter = { cwd = true } },
          buffers = { layout = { preset = "vscode" } },
          recent = { layout = { preset = "vscode" } },
          commands = { layout = { preset = "vscode" } },
          keymaps = { layout = { preset = "vscode" } },
        },
      },
    },
    keys = {
      { "<C-p>", function() Snacks.picker.smart() end, desc = "Go to file (palette)" },
      -- Recent files with a preview on the right, like JetBrains Ctrl+E.
      { "<C-e>", function() Snacks.picker.recent({ layout = { preset = "default" } }) end, desc = "Recent files" },
      { "<C-S-p>", function() Snacks.picker.commands() end, desc = "Command palette" },
      -- The bottom terminal is the TERMINAL tab of the bottom panel (lua/ui/panel.lua):
      -- <C-/> or <C-`>, set in config/keymaps.lua.
    },
  },

  -- Completion menu (VS Code suggest widget): icon, name, dim detail; at most 10 rows;
  -- a gray preview of the selected item in the line; docs on the right.
  {
    "saghen/blink.cmp",
    optional = true,
    opts = {
      completion = {
        menu = {
          border = "rounded",
          max_height = 10,
          draw = {
            columns = { { "kind_icon" }, { "label", "label_description", gap = 1 }, { "source_name" } },
            components = {
              source_name = { text = function(ctx) return ctx.source_name:lower() end, highlight = "BlinkCmpSource" },
            },
          },
        },
        documentation = { auto_show = true, auto_show_delay_ms = 200, window = { border = "rounded", max_width = 80 } },
        ghost_text = { enabled = true },
      },
      signature = { window = { border = "rounded" } },
    },
  },

  -- Key help after <leader>: a small box in the corner (Helix / Zed), not across the screen.
  { "folke/which-key.nvim", opts = { preset = "helix" } },

  -- Notifications: bottom right, newest at the bottom (VS Code). <leader>n shows the history.
  { "folke/snacks.nvim", opts = { notifier = { top_down = false, timeout = 3000 } } },

  -- Hover docs (K): at most 80 columns wide, 25 rows high.
  {
    "folke/noice.nvim",
    optional = true,
    opts = { views = { hover = { size = { max_width = 80, max_height = 25 }, border = { style = "rounded" } } } },
  },

  -- Peek definition / references in a box, without leaving the file (VS Code Alt+F12).
  -- In the box: <CR> opens the location, q closes.
  {
    "dnlhc/glance.nvim",
    cmd = "Glance",
    opts = {
      height = 16,
      border = { enable = true, top_char = "─", bottom_char = "─" },
      theme = { enable = true, mode = "darken" },
    },
    keys = {
      { "gp", "<cmd>Glance definitions<cr>", desc = "Peek definition" },
      { "gP", "<cmd>Glance references<cr>", desc = "Peek references" },
    },
  },

  -- Claude panel on the right (Cursor / Zed style). <leader>ac opens it.
  -- Claude's edits open as a diff: <leader>aa accepts, <leader>ad rejects.
  {
    "coder/claudecode.nvim",
    optional = true,
    opts = {
      terminal = { split_side = "right", split_width_percentage = 0.34, provider = "snacks" },
      diff_opts = { layout = "vertical", open_in_new_tab = false },
    },
  },

  -- Zen mode (<leader>uz): centered text, no panels. Good for reading specs.
  {
    "folke/snacks.nvim",
    opts = {
      zen = {
        toggles = { dim = false, git_signs = false, diagnostics = false, inlay_hints = false },
        win = { width = 100, backdrop = { transparent = false, blend = 40 } },
      },
    },
  },

  -- Search and replace (<leader>sr) in a sidebar on the right, with a preview of every change.
  {
    "MagicDuck/grug-far.nvim",
    optional = true,
    opts = { windowCreationCommand = "botright vertical 72split" },
  },

  -- No cursor animation: the smear-cursor extra is off (removed from lazyvim.json).
  { "sphamba/smear-cursor.nvim", enabled = false },
}
