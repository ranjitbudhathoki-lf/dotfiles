-- <leader>e: the file tree as a centered float (Snacks explorer).
-- Picking a file opens it and closes the tree.
local M = {}

function M.open()
  Snacks.picker.explorer({
    layout = { preset = "next_small", preview = false },
    auto_close = true,
    jump = { close = true },
    follow_file = true,
    hidden = true,
    ignored = false,
    exclude = { ".git", "node_modules", "__pycache__", ".pytest_cache", ".mypy_cache", ".ruff_cache", ".venv", "venv", "dist", "coverage" },
    git_status = true,
    diagnostics = true,
    focus = "list",
  })
end

return M
