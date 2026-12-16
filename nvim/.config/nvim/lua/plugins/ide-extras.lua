-- IDE parts that LazyVim does not set up by itself.
return {
  -- Markdown looks like a document (headings, code blocks, tables). <leader>um toggles it.
  -- Not the LazyVim Markdown extra: that extra also formats Markdown on save,
  -- which would change Lane's docs.
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = { "markdown" },
    opts = {
      file_types = { "markdown" },
      code = { sign = false, width = "block", right_pad = 1 },
      heading = { sign = false },
      checkbox = { enabled = true },
      -- Plain text in a review: rendered Markdown would hide what changed.
      ignore = function(buf)
        if vim.api.nvim_buf_get_name(buf):match("^diffview://") then return true end
        for _, w in ipairs(vim.fn.win_findbuf(buf)) do
          if vim.wo[w].diff then return true end
        end
        return false
      end,
    },
    config = function(_, opts)
      require("render-markdown").setup(opts)
      Snacks.toggle({
        name = "Render Markdown",
        get = require("render-markdown").get,
        set = require("render-markdown").set,
      }):map("<leader>um")
    end,
  },

  -- Tests in the editor (neotest, from the test.core extra): <leader>tr nearest,
  -- <leader>tt file, <leader>ts test tree. Python uses the project's .venv and
  -- skips integration tests (as in the Inbox "t" key). TypeScript uses Vitest.
  {
    "nvim-neotest/neotest",
    dependencies = { "marilari88/neotest-vitest" },
    opts = function(_, opts)
      opts.adapters = opts.adapters or {}
      opts.adapters["neotest-python"] = {
        runner = "pytest",
        args = { "-m", "not integration" },
        python = function()
          local venv = vim.fn.getcwd() .. "/.venv/bin/python"
          return vim.fn.executable(venv) == 1 and venv or "python3"
        end,
      }
      opts.adapters["neotest-vitest"] = {}
    end,
  },
}
