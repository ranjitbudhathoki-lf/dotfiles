-- <leader>a: the agent (Claude) pane.
-- In tmux: a tmux pane on the right, 40 % wide, in the current folder. Press
-- <leader>a again to close it. The pane id is kept in the tmux window option
-- @agent_pane. Outside tmux: a Snacks terminal split on the right.
-- The command is $NVIM_NEXT_AGENT_CMD, else "claude".
local M = {}

local function cmd() return (vim.env.NVIM_NEXT_AGENT_CMD and vim.env.NVIM_NEXT_AGENT_CMD ~= "") and vim.env.NVIM_NEXT_AGENT_CMD or "claude" end

local function tmux(args)
  local r = vim.system(vim.list_extend({ "tmux" }, args), { text = true }):wait(2000)
  return r.code == 0 and vim.trim(r.stdout or "") or nil
end

-- The agent pane of this tmux window, if it still exists.
function M.pane()
  local me = vim.env.TMUX_PANE
  local id = tmux({ "show", "-wqv", "-t", me, "@agent_pane" })
  if not id or id == "" then return nil end
  -- The pane must exist and be in the same window as Neovim.
  local win = tmux({ "display", "-p", "-t", id, "#{window_id}" })
  local mywin = tmux({ "display", "-p", "-t", me, "#{window_id}" })
  if win and win ~= "" and win == mywin then return id end
  tmux({ "set", "-wu", "-t", me, "@agent_pane" })
  return nil
end

function M.toggle()
  if not (vim.env.TMUX and vim.env.TMUX_PANE) then
    Snacks.terminal(cmd(), { cwd = vim.fn.getcwd(), win = { position = "right", width = 0.4 } })
    return
  end
  local me = vim.env.TMUX_PANE
  local id = M.pane()
  if id then
    tmux({ "kill-pane", "-t", id })
    tmux({ "set", "-wu", "-t", me, "@agent_pane" })
    return
  end
  id = tmux({ "split-window", "-h", "-l", "40%", "-c", vim.fn.getcwd(), "-t", me, "-P", "-F", "#{pane_id}", cmd() })
  if not id or id == "" then return vim.notify("Could not open the agent pane", vim.log.levels.ERROR) end
  tmux({ "set", "-w", "-t", me, "@agent_pane", id })
end

return M
