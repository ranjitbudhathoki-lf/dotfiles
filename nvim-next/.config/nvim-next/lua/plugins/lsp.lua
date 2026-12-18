-- Code intelligence: language servers (vim.lsp.config / vim.lsp.enable with the
-- configs of nvim-lspconfig), completion (blink.cmp), formatting (conform.nvim),
-- treesitter. The servers come from the classic config's Mason folder (see init.lua).
return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    config = function()
      -- blink.cmp adds its completion capabilities to vim.lsp.config("*") when it loads.
      vim.lsp.config("lua_ls", {
        settings = {
          Lua = {
            runtime = { version = "LuaJIT" },
            workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME } },
            diagnostics = { globals = { "vim", "Snacks" } },
            completion = { callSnippet = "Replace" },
          },
        },
      })
      -- Use the project's .venv, so imports resolve. A Lane worktree without its
      -- own .venv uses the main checkout's .venv.
      vim.lsp.config("pyright", {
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
      })
      -- ruff speaks UTF-16 like pyright, so both use the same positions in a buffer.
      vim.lsp.config("ruff", { capabilities = { general = { positionEncodings = { "utf-16" } } } })
      -- ruff does lint and imports; pyright does hover and types.
      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("next_lsp", { clear = true }),
        callback = function(ev)
          local client = vim.lsp.get_client_by_id(ev.data.client_id)
          if client and client.name == "ruff" then client.server_capabilities.hoverProvider = false end
        end,
      })
      -- After startup: the servers start for the open buffers then, so the first
      -- screen does not wait for them.
      vim.schedule(function() vim.lsp.enable({ "vtsls", "eslint", "pyright", "ruff", "lua_ls", "jsonls" }) end)
    end,
  },

  {
    "saghen/blink.cmp",
    version = "1.*",
    event = { "InsertEnter", "CmdlineEnter" },
    opts = {
      keymap = { preset = "default" },
      appearance = { nerd_font_variant = "mono" },
      completion = {
        menu = { border = "single", max_height = 10 },
        documentation = { auto_show = true, auto_show_delay_ms = 200, window = { border = "single", max_width = 80 } },
        ghost_text = { enabled = true },
      },
      signature = { enabled = true, window = { border = "single" } },
      sources = { default = { "lsp", "path", "buffer" } },
      fuzzy = { implementation = "prefer_rust" },
    },
  },

  {
    "stevearc/conform.nvim",
    event = "BufWritePre",
    cmd = "ConformInfo",
    opts = {
      formatters_by_ft = {
        javascript = { "prettier" },
        javascriptreact = { "prettier" },
        typescript = { "prettier" },
        typescriptreact = { "prettier" },
        json = { "prettier" },
        jsonc = { "prettier" },
        css = { "prettier" },
        scss = { "prettier" },
        markdown = { "prettier" },
        python = { "ruff_format" },
        lua = { "stylua" },
        sh = { "shfmt" },
        bash = { "shfmt" },
      },
      -- Format on save, as in the classic LazyVim config (vim.g.autoformat; <leader>uf).
      format_on_save = function(buf)
        if vim.g.autoformat == false or vim.b[buf].autoformat == false then return end
        return { timeout_ms = 3000, lsp_format = "fallback" }
      end,
    },
  },

  -- Parsers come from the classic config's folder (~/.local/share/nvim/site, added to
  -- the runtimepath in init.lua). This plugin is only here for :TSInstall / :TSUpdate,
  -- which install into nvim-next's own data folder.
  {
    "nvim-treesitter/nvim-treesitter",
    branch = "main",
    cmd = { "TSInstall", "TSUpdate", "TSUninstall" },
    opts = { install_dir = vim.fn.stdpath("data") .. "/site" },
  },
}
