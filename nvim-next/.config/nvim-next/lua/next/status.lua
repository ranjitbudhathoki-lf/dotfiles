-- ONE status line, shared with tmux.
-- Inside tmux: Neovim has no status line. It writes a short status string into
-- the tmux pane option @nvim_status, and the tmux status line shows it:
--   NORMAL  349-ui-fixes +3 ~1  ✘1 ▲2  14:3
-- Outside tmux: laststatus=3 and the same information in Neovim's own status line.
local M = {}

local MODES = {
  n = "NORMAL", no = "NORMAL", i = "INSERT", ic = "INSERT", ix = "INSERT",
  v = "VISUAL", V = "V-LINE", ["\22"] = "V-BLOCK", s = "SELECT", S = "S-LINE", ["\19"] = "S-BLOCK",
  R = "REPLACE", Rv = "REPLACE", c = "COMMAND", cv = "EX", r = "PROMPT", rm = "MORE",
  ["!"] = "SHELL", t = "TERMINAL", nt = "NORMAL",
}

-- Branch name of the current folder, when gitsigns has none (cached per folder).
local branch_cache = {}
local function folder_branch()
  local cwd = vim.fn.getcwd()
  if branch_cache[cwd] == nil then
    branch_cache[cwd] = false
    vim.system({ "git", "-C", cwd, "branch", "--show-current" }, { text = true }, function(r)
      branch_cache[cwd] = r.code == 0 and vim.trim(r.stdout or "") or ""
      vim.schedule(function() M.refresh() end)
    end)
  end
  return branch_cache[cwd] or ""
end

-- The parts of the status, each { text, role }. Roles: mode, dim, err, warn, ok.
function M.parts()
  local mode = vim.api.nvim_get_mode().mode
  local label = MODES[mode] or MODES[mode:sub(1, 1)] or mode:upper()
  local role = "mode"
  local first = mode:sub(1, 1)
  if first == "i" or first == "t" then role = "ok"
  elseif first == "R" then role = "err"
  elseif first == "c" then role = "warn" end
  local out = { { label, role } }

  -- In a review with the file list closed: "REVIEW 12/40 read · ✎ 3".
  local review = ""
  if package.loaded["review.core"] and package.loaded["diffview.lib"] then
    local ok, v = pcall(function() return require("diffview.lib").get_current_view() end)
    if ok and v and v.lane then
      local ok2, st = pcall(function() return require("review.core").status() end)
      if ok2 and st and st ~= "" then review = st end
    end
  end
  if review ~= "" then table.insert(out, { "  " .. review, "dim" }) end

  local g = vim.b.gitsigns_status_dict
  local branch = (g and g.head) or vim.b.gitsigns_head or vim.g.gitsigns_head
  if not branch or branch == "" then branch = folder_branch() end
  local git = branch or ""
  if g then
    if (g.added or 0) > 0 then git = git .. " +" .. g.added end
    if (g.changed or 0) > 0 then git = git .. " ~" .. g.changed end
    if (g.removed or 0) > 0 then git = git .. " -" .. g.removed end
  end
  if vim.trim(git) ~= "" then table.insert(out, { "  " .. vim.trim(git), "dim" }) end

  local counts = vim.diagnostic.count(0)
  local e = counts[vim.diagnostic.severity.ERROR] or 0
  local w = counts[vim.diagnostic.severity.WARN] or 0
  if e > 0 or w > 0 then
    table.insert(out, { "  ", "dim" })
    if e > 0 then table.insert(out, { "✘" .. e .. (w > 0 and " " or ""), "err" }) end
    if w > 0 then table.insert(out, { "▲" .. w, "warn" }) end
  end

  local rec = vim.fn.reg_recording()
  if rec ~= "" then table.insert(out, { "  rec @" .. rec, "err" }) end

  local cur = vim.api.nvim_win_get_cursor(0)
  table.insert(out, { "  " .. cur[1] .. ":" .. (cur[2] + 1), "dim" })
  return out
end

-- tmux string with theme colors as hex. "#" in user text becomes "##".
function M.tmux_string()
  local t = require("next.theme").get()
  local color = { mode = t.acc, dim = t.dim, err = t.err, warn = t.warn, ok = t.ok }
  local s = {}
  for i, p in ipairs(M.parts()) do
    local text = p[1]:gsub("#", "##")
    local style = "fg=" .. color[p[2]] .. ((i == 1) and ",bold" or "")
    table.insert(s, "#[" .. style .. "]" .. text .. "#[default]")
  end
  return table.concat(s)
end

-- Neovim's own status line (outside tmux).
local HL = { mode = "NextStatusMode", dim = "NextStatusDim", err = "NextStatusErr", warn = "NextStatusWarn", ok = "NextStatusOk" }
function M.statusline()
  local s = { " " }
  local parts = M.parts()
  local pos = table.remove(parts) -- the position goes to the right
  for i, p in ipairs(parts) do
    local hl = HL[p[2]]
    if i == 1 then hl = p[2] == "mode" and "NextStatusMode" or HL[p[2]] end
    table.insert(s, "%#" .. hl .. "#" .. p[1]:gsub("%%", "%%%%"))
  end
  table.insert(s, "%=%#NextStatusDim#" .. vim.trim(pos[1]) .. " ")
  return table.concat(s)
end

-- tmux ---------------------------------------------------------------------

local last, job, leaving
function M.refresh()
  if leaving then return end
  if not M.in_tmux then
    vim.cmd.redrawstatus()
    return
  end
  local ok, s = pcall(M.tmux_string)
  if not ok or s == last then return end
  last = s
  job = vim.system({ "tmux", "set", "-p", "-t", vim.env.TMUX_PANE, "@nvim_status", s })
end

-- Remove the option. Waits for a "tmux set" that may still run, so it cannot come after.
local function clear()
  if job then pcall(job.wait, job, 500) end
  vim.system({ "tmux", "set", "-pu", "-t", vim.env.TMUX_PANE, "@nvim_status" }):wait(1000)
  last = nil
end

-- CursorMoved: at most 4 updates a second.
local timer, pending = nil, false
local function throttled()
  if timer and timer:is_active() then
    pending = true
    return
  end
  M.refresh()
  timer = timer or vim.uv.new_timer()
  timer:start(250, 0, vim.schedule_wrap(function()
    if pending then
      pending = false
      M.refresh()
    end
  end))
end

function M.setup()
  M.in_tmux = vim.env.TMUX ~= nil and vim.env.TMUX ~= "" and vim.env.TMUX_PANE ~= nil
  local group = vim.api.nvim_create_augroup("next_status", { clear = true })
  if not M.in_tmux then
    vim.o.statusline = "%{%v:lua.require'next.status'.statusline()%}"
    -- The status line redraws by itself; these keep it current while idle.
    vim.api.nvim_create_autocmd("DiagnosticChanged", { group = group, callback = function() vim.cmd.redrawstatus() end })
    vim.api.nvim_create_autocmd("User", { group = group, pattern = "GitSignsUpdate", callback = function() vim.cmd.redrawstatus() end })
    return
  end
  vim.api.nvim_create_autocmd(
    { "ModeChanged", "BufEnter", "BufWritePost", "DiagnosticChanged", "CursorHold", "CursorHoldI", "FocusGained",
      "RecordingEnter", "RecordingLeave", "ColorScheme", "TabEnter", "DirChanged", "VimResume" },
    { group = group, callback = function() vim.schedule(M.refresh) end }
  )
  vim.api.nvim_create_autocmd("User", {
    group = group,
    pattern = "GitSignsUpdate",
    callback = function() vim.schedule(M.refresh) end,
  })
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, { group = group, callback = throttled })
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = group,
    callback = function()
      leaving = true
      clear()
    end,
  })
  -- Ctrl-Z: the shell owns the pane now. VimResume (above) writes the status again.
  vim.api.nvim_create_autocmd("VimSuspend", { group = group, callback = clear })
  vim.schedule(M.refresh)
end

return M
