-- "Lane finished a task" notification. Every 20 seconds it reads task.yaml
-- of each Lane worktree. When a task's status changes to "done", it shows a
-- notification. Only reads files; one "git worktree list" per repo per check.
local lane = require("review.lane")

local M = {}
local INTERVAL_MS = 20000
local timer, last, repos, repos_at = nil, {}, nil, 0

local function check()
  if not repos or os.time() - repos_at > 600 then
    repos, repos_at = lane.repos(), os.time()
  end
  for _, repo in ipairs(repos) do
    for _, wt in ipairs(lane.worktrees(repo)) do
      local dir = lane.task_dir(wt.path)
      local yaml = dir and lane.read_file(dir .. "/task.yaml")
      local status = yaml and yaml:match("\nstatus:%s*([%w_%-]+)")
      if status then
        local before = last[wt.path]
        last[wt.path] = status
        if before and before ~= "done" and status == "done" then
          local t = lane.task_info(wt.path) or {}
          local tests = t.tests and ((t.tests.failed or 0) > 0 and (" · tests ✗ " .. t.tests.failed) or (" · tests ✓ " .. (t.tests.passed or "?"))) or ""
          vim.notify(
            (t.title or wt.branch) .. tests .. "\n<leader>L opens the Lane Inbox",
            vim.log.levels.INFO,
            { title = "✓ Lane finished a task", timeout = 15000 }
          )
        end
      end
    end
  end
end

function M.start()
  if timer then return end
  if #lane.repos() == 0 then return end -- not in a Lane project
  timer = vim.uv.new_timer()
  timer:start(1000, INTERVAL_MS, vim.schedule_wrap(function()
    local ok, err = pcall(check)
    if not ok then
      timer:stop()
      vim.notify("Lane watcher stopped: " .. tostring(err), vim.log.levels.WARN)
    end
  end))
end

return M
