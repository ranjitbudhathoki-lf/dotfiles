-- :LaneReview opens the review of the Lane task in the current folder,
-- without the picker. It does the same as choosing this task in <leader>R.
-- The tmux task rail starts "nvim -c LaneReview" inside a task worktree, so
-- the command waits until Neovim has started.
local M = {}

local function real(p) return p and (vim.uv.fs_realpath(p) or p) or nil end

-- Pick a task to review (the classic <leader>gR picker).
function M.pick()
  local core = require("review.core")
  core.pick_branch(function(item, base, all)
    core.open_diff({ base = base, base_label = item.base_label, branch = item.branch, path = item.path, title = item.title }, not all)
  end)
end

function M.open_cwd(opts)
  opts = opts or {}
  local top = vim.fn.systemlist({ "git", "rev-parse", "--show-toplevel" })[1]
  if vim.v.shell_error ~= 0 or not top then
    return vim.notify("LaneReview: not a git repository", vim.log.levels.ERROR)
  end
  top = real(top)
  local branch = vim.trim(vim.fn.system({ "git", "branch", "--show-current" }))
  local core = require("review.core")
  local bases = core.base_refs()
  if #bases == 0 then return vim.notify("LaneReview: no base branch found", vim.log.levels.ERROR) end
  local items = core.collect_items(bases) or {}
  local found
  for _, it in ipairs(items) do
    if it.path and real(it.path) == top then found = it break end
  end
  if not found then
    for _, it in ipairs(items) do
      if it.branch == branch then found = it break end
    end
  end
  if not found then
    return vim.notify("LaneReview: no task for this folder (branch " .. (branch ~= "" and branch or "?") .. ")", vim.log.levels.WARN)
  end
  core.open_diff({
    base = found.base, base_label = found.base_label, branch = found.branch, path = found.path, title = found.title,
  }, not opts.all)
end

function M.setup()
  vim.api.nvim_create_user_command("LaneReview", function(c)
    local run = function() M.open_cwd({ all = c.bang }) end
    if vim.v.vim_did_enter == 1 then
      run()
    else
      -- Started with "nvim -c LaneReview": wait for the end of startup.
      vim.api.nvim_create_autocmd("VimEnter", { once = true, callback = function() vim.schedule(run) end })
    end
  end, { bang = true, desc = "Review the Lane task of this folder (! = all files)" })
end

return M
