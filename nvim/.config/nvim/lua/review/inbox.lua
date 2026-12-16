-- Lane Inbox: all Lane tasks of all repos in one list, with their review state.
-- Open with <leader>L (or "i" on the start screen).
--
-- Per task it reads: Lane's task.yaml (status, base_ref), behavior-spec.md
-- (title), verification.md (tests), git (commits, files, age, merged), and the
-- review files in .git/reviews/ (files read, notes, when notes were sent).
-- Merged tasks are hidden.
local lane = require("review.lane")

local M = {}
local NS = vim.api.nvim_create_namespace("lane_inbox")
local FALLBACK_BASES = { "dev", "develop", "staging", "main", "master" }

-- Labels, in display order.
local STATES = {
  { key = "answered", label = "NOTES ANSWERED?", hl = "InboxChipAnswered" },
  { key = "new", label = "NEEDS REVIEW", hl = "InboxChipNew" },
  { key = "review", label = "IN REVIEW", hl = "InboxChipProgress" },
  { key = "ready", label = "READY FOR PR", hl = "InboxChipReady" },
  { key = "sent", label = "NOTES SENT", hl = "InboxChipNotes" },
  { key = "working", label = "LANE WORKING", hl = "InboxChipWorking" },
  { key = "stale", label = "STALE", hl = "InboxChipStale" },
}
local ORDER = {}
for i, s in ipairs(STATES) do ORDER[s.key] = i end

local function fallback_base(repo)
  local cmds = {}
  for _, n in ipairs(FALLBACK_BASES) do
    table.insert(cmds, { repo, { "rev-parse", "--verify", "--quiet", n .. "^{commit}" } })
    table.insert(cmds, { repo, { "rev-parse", "--verify", "--quiet", "origin/" .. n .. "^{commit}" } })
  end
  local r = lane.git_many(cmds)
  for i, n in ipairs(FALLBACK_BASES) do
    if r[2 * i - 1] then return n end
    if r[2 * i] then return "origin/" .. n end
  end
end

-- All tasks of all repos.
function M.collect()
  local tasks = {}
  for _, repo in ipairs(lane.repos()) do
    -- Integration branch from .lane/lane.config (integration_branch), remote first.
    local cfg = lane.read_file(repo .. "/.lane/lane.config") or ""
    local integ = cfg:match('integration_branch"?%s*[:=]%s*"([^"]+)"')
    local fb
    if integ then
      local r = lane.git_many({
        { repo, { "rev-parse", "--verify", "--quiet", "origin/" .. integ .. "^{commit}" } },
        { repo, { "rev-parse", "--verify", "--quiet", integ .. "^{commit}" } },
      })
      fb = r[1] and ("origin/" .. integ) or r[2] and integ or nil
    end
    fb = fb or fallback_base(repo)
    -- Lane worktrees of this repo (task files only, no git yet).
    local list = {}
    for _, wt in ipairs(lane.worktrees(repo)) do
      local info = lane.task_info(wt.path)
      if info then
        table.insert(list, { repo = repo, path = wt.path, branch = wt.branch, info = info, fb = fb })
      end
    end

    -- Batch 1 (parallel): where each task started (reflog), and its base_ref.
    local cmds = {}
    for _, t in ipairs(list) do
      vim.list_extend(cmds, {
        { t.path, { "reflog", "show", "--format=%H%x09%gs", "refs/heads/" .. t.branch } },
        { t.path, { "rev-parse", "--verify", "--quiet", (t.info.base_ref or "HEAD") .. "^{commit}" } },
      })
    end
    local out = lane.git_many(cmds)
    for i, t in ipairs(list) do
      local last = (out[2 * i - 1] or ""):match("([^\n]+)$") or ""
      local sha, msg = last:match("^(%x+)\t(.*)$")
      local ref = t.info.base_ref
      local name = ref and not ref:match("^%x+$") and ref or "start"
      if sha and msg and msg:match("^branch: Created from") then
        t.base, t.base_label = sha, name .. " @ " .. sha:sub(1, 7)
      elseif ref and out[2 * i] then
        t.base, t.base_label = ref, ref
      else
        t.base, t.base_label = fb, fb
      end
    end

    -- Batch 2 (parallel): age, commits, changed files, merged.
    cmds = {}
    for _, t in ipairs(list) do
      vim.list_extend(cmds, {
        { t.path, { "log", "-1", "--format=%ct%x09%cr" } },
        { t.path, { "rev-list", "--count", (t.base or "HEAD") .. ".." .. t.branch } },
        { t.path, { "diff", "--name-only", (t.base or "HEAD") .. "...HEAD", "--", ".", ":(exclude)docs/" } },
        -- Merged into the integration branch (dev) = done, hidden.
        { t.path, { "merge-base", "--is-ancestor", t.branch, fb or "HEAD" } },
      })
    end
    out = lane.git_many(cmds)
    for i, t in ipairs(list) do
      local o = (i - 1) * 4
      local ts, age = (out[o + 1] or ""):match("^(%d+)\t(.*)$")
      t.ts, t.age = tonumber(ts) or 0, age or ""
      t.commits = tonumber(out[o + 2] or "") or 0
      t.files = {}
      for f in (out[o + 3] or ""):gmatch("[^\n]+") do table.insert(t.files, f) end
      t.merged = fb ~= nil and out[o + 4] ~= false
      if t.base and not t.merged then table.insert(tasks, t) end
    end
  end

  for _, t in ipairs(tasks) do
    local read = lane.read_state(t.branch, t.path)
    local nread = 0
    for _, f in ipairs(t.files) do if lane.is_read(read, t.path, f) then nread = nread + 1 end end
    t.nread = nread
    local _, open = lane.notes(t.branch, t.path)
    t.open_notes = open
    t.sent = lane.sent_time(t.branch, t.path)
    local status = t.info.status
    if status == "in_progress" or status == "queued" then
      t.state = "working"
    elseif open > 0 and t.sent and t.ts > t.sent then
      t.state = "answered"
    elseif open > 0 and t.sent then
      t.state = "sent"
    elseif #t.files > 0 and nread == #t.files and open == 0 then
      t.state = "ready"
    elseif nread > 0 or open > 0 then
      t.state = "review"
    elseif os.time() - t.ts > 14 * 86400 then
      t.state = "stale"
    else
      t.state = "new"
    end
  end
  local repo_order = {}
  for i, r in ipairs(lane.repos()) do repo_order[r] = i end
  table.sort(tasks, function(a, b)
    if a.state ~= b.state then return ORDER[a.state] < ORDER[b.state] end
    if a.repo ~= b.repo then return (repo_order[a.repo] or 99) < (repo_order[b.repo] or 99) end
    return a.ts > b.ts
  end)
  return tasks
end

local sw = vim.fn.strdisplaywidth
local function pad(s, n)
  if sw(s) > n then return vim.fn.strcharpart(s, 0, n - 1) .. "…" end
  return s .. string.rep(" ", n - sw(s))
end

local state_of = {}
for _, s in ipairs(STATES) do state_of[s.key] = s end

-- Draw the inbox into buf. Returns line -> task.
local function draw(buf, tasks)
  local lines, marks, line_task = {}, {}, {}
  local function add(text, hls, task)
    table.insert(lines, text)
    if task then line_task[#lines] = task end
    for _, h in ipairs(hls or {}) do table.insert(marks, { #lines - 1, h[1], h[2], h[3] }) end
  end

  local hour = tonumber(os.date("%H"))
  local hello = hour < 12 and "Good morning" or hour < 18 and "Good afternoon" or "Good evening"
  local count = {}
  for _, t in ipairs(tasks) do count[t.state] = (count[t.state] or 0) + 1 end
  local waiting = (count.new or 0) + (count.answered or 0)
  add("")
  local title = ("  %s. %s"):format(hello, waiting == 0 and "Nothing waits for your review." or (waiting .. (waiting == 1 and " task waits" or " tasks wait") .. " for your review."))
  add(title, { { 0, #title, "InboxTitle" } })
  local repos = vim.tbl_map(function(r) return vim.fn.fnamemodify(r, ":t") end, lane.repos())
  local sub = "  " .. table.concat(repos, " · ") .. " · updated " .. os.date("%H:%M:%S")
  add(sub, { { 0, #sub, "InboxDim" } })
  add("")

  -- Summary: "  3 need review   2 in review   4 notes sent   2 ready for PR"
  local parts = {
    { (count.new or 0) + (count.answered or 0), "need review", "InboxChipNew" },
    { count.review or 0, "in review", "InboxChipProgress" },
    { count.sent or 0, "notes sent", "InboxChipNotes" },
    { count.ready or 0, "ready for PR", "InboxChipReady" },
    { count.working or 0, "Lane working", "InboxChipWorking" },
  }
  local s, hls = "  ", {}
  for _, p in ipairs(parts) do
    local n = " " .. p[1] .. " "
    table.insert(hls, { #s, #s + #n, p[3] })
    s = s .. n .. " " .. p[2] .. (p == parts[#parts] and "" or "    ")
  end
  add(s, hls)
  add("")

  -- One section per state ("NEEDS REVIEW  3"), the repo name on each task.
  local width = math.max(vim.api.nvim_win_get_width(vim.fn.bufwinid(buf) ~= -1 and vim.fn.bufwinid(buf) or 0), 80)
  local title_w = math.max(width - 4 - 2 - 14 - 2 - 16 - 2 - 14, 24)
  local section
  for _, t in ipairs(tasks) do
    local st = state_of[t.state]
    if t.state ~= section then
      section = t.state
      local h = "  " .. st.label
      local n = "  " .. count[t.state]
      add("")
      add(h .. n, { { 0, #h, "InboxRepo" }, { #h, #h + #n, "InboxDim" } })
    end
    -- Detail for the state: read %, open notes, days without change.
    local detail = ""
    if t.state == "review" and #t.files > 0 then detail = math.floor(t.nread * 100 / #t.files) .. "% read" end
    if t.state == "sent" or t.state == "answered" then detail = t.open_notes .. (t.open_notes == 1 and " note" or " notes") end
    if t.state == "stale" then detail = math.floor((os.time() - t.ts) / 86400) .. " days" end

    local tests, tests_hl = "", "InboxDim"
    if t.info.tests then
      if (t.info.tests.failed or 0) > 0 then
        tests, tests_hl = "tests ✗ " .. t.info.tests.failed, "InboxBad"
      else
        tests, tests_hl = "tests ✓ " .. (t.info.tests.passed or "?"), "InboxOk"
      end
    elseif t.state == "working" then
      tests = "Lane working…"
    end

    local name = "    " .. pad(t.info.title or t.branch, title_w) .. "  "
    local chip = pad(detail, 14)
    local line1 = name .. chip .. "  " .. pad(tests, 16) .. "  " .. t.age
    local c0 = #name
    add(line1, {
      { 4, #name, "InboxTaskTitle" },
      { c0, c0 + #detail, st.hl },
      { c0 + #chip + 2, c0 + #chip + 2 + #tests, tests_hl },
      { #line1 - #t.age, #line1, "InboxDim" },
    }, t)
    local repo = vim.fn.fnamemodify(t.repo, ":t")
    local line2 = ("      %s · %s ← %s · %d commits · %d files"):format(repo, t.branch, t.base_label, t.commits, #t.files)
    add(line2, { { 0, 6 + #repo, "InboxRepoName" }, { 6 + #repo, #line2, "InboxDim" } }, t)
  end

  if #tasks == 0 then add("  No Lane tasks found.", { { 0, 22, "InboxDim" } }) end
  add("")
  add("")
  local help = "  ⏎ review   c commits   t run tests   p create PR   n notes   P preview   R refresh   q close"
  add(help, { { 0, #help, "InboxDim" } })

  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(buf, NS, 0, -1)
  for _, m in ipairs(marks) do
    pcall(vim.api.nvim_buf_set_extmark, buf, NS, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end
  return line_task
end


-- ---------------------------------------------------------------------------
-- Preview pane (right): details of the task under the cursor.
-- ---------------------------------------------------------------------------

local PNS = vim.api.nvim_create_namespace("lane_inbox_preview")

local function preview_lines(t)
  local lines, marks = {}, {}
  local function add(text, hl)
    table.insert(lines, text)
    if hl then table.insert(marks, { #lines - 1, 0, #text, hl }) end
  end
  local st = state_of[t.state]
  add("")
  add(" " .. (t.info.title or t.branch), "InboxTaskTitle")
  add(" " .. vim.fn.fnamemodify(t.repo, ":t") .. " · " .. t.branch, "InboxDim")
  add("")
  add(" " .. st.label .. " · " .. t.age, st.hl)
  add(" base   " .. (t.base_label or "?"), "InboxDim")
  local tests = t.info.tests
  if tests then
    add(" tests  " .. ((tests.failed or 0) > 0 and ("✗ " .. tests.failed .. " failed") or ("✓ " .. (tests.passed or "?") .. " passed"))
      .. ((t.info.flags or 0) > 0 and (" · " .. t.info.flags .. " critic flags") or ""), (tests.failed or 0) > 0 and "InboxBad" or "InboxOk")
  end
  add(" read   " .. t.nread .. "/" .. #t.files .. " files" .. (t.open_notes > 0 and (" · ✎ " .. t.open_notes .. " open notes") or ""), "InboxDim")
  if t.state == "answered" then add(" ⏎ opens only what changed since your notes", "InboxChipAnswered") end

  -- Commits (newest first), loaded once per task.
  if not t._log then
    t._log = lane.git(t.path, { "log", "--format=%h %s", "-n", "12", (t.base or "HEAD") .. ".." .. t.branch }) or ""
  end
  add("")
  add(" COMMITS  " .. t.commits, "InboxRepo")
  for l in t._log:gmatch("[^\n]+") do add("  " .. l) end
  if t.commits > 12 then add("  … " .. (t.commits - 12) .. " more", "InboxDim") end

  -- Changed files by group (docs are left out, as in the list).
  add("")
  add(" FILES  " .. #t.files, "InboxRepo")
  local by_group = {}
  for _, f in ipairs(t.files) do
    local g = lane.group_of(f)
    by_group[g] = by_group[g] or {}
    table.insert(by_group[g], f)
  end
  local shown = 0
  for _, g in ipairs(lane.GROUPS) do
    for _, f in ipairs(by_group[g] or {}) do
      if shown < 18 then
        local read = lane.is_read(lane.read_state(t.branch, t.path), t.path, f)
        add("  " .. (read and "✓ " or "  ") .. f, read and "InboxDim" or nil)
        shown = shown + 1
      end
    end
  end
  if #t.files > shown then add("  … " .. (#t.files - shown) .. " more", "InboxDim") end
  return lines, marks
end

local P = { buf = nil, win = nil, task = nil }

local function preview_show(t)
  if not (P.win and vim.api.nvim_win_is_valid(P.win)) then return end
  if not t or t == P.task then return end
  P.task = t
  local lines, marks = preview_lines(t)
  vim.bo[P.buf].modifiable = true
  vim.api.nvim_buf_set_lines(P.buf, 0, -1, false, lines)
  vim.bo[P.buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(P.buf, PNS, 0, -1)
  for _, m in ipairs(marks) do
    pcall(vim.api.nvim_buf_set_extmark, P.buf, PNS, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end
end

local function preview_open()
  if P.win and vim.api.nvim_win_is_valid(P.win) then return end
  local back = vim.api.nvim_get_current_win()
  P.buf = vim.api.nvim_create_buf(false, true)
  vim.bo[P.buf].bufhidden = "wipe"
  vim.bo[P.buf].filetype = "laneinboxpreview"
  vim.cmd("botright vsplit")
  P.win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(P.win, P.buf)
  vim.api.nvim_win_set_width(P.win, math.max(math.floor(vim.o.columns * 0.36), 48))
  local wo = vim.wo[P.win]
  wo.number, wo.relativenumber, wo.signcolumn, wo.statuscolumn, wo.foldcolumn = false, false, "no", "", "0"
  wo.wrap, wo.list, wo.cursorline, wo.winfixwidth, wo.spell = false, false, false, true, false
  P.task = nil
  vim.api.nvim_set_current_win(back)
end

local function preview_toggle()
  if P.win and vim.api.nvim_win_is_valid(P.win) then
    pcall(vim.api.nvim_win_close, P.win, true)
    P.win = nil
  else
    preview_open()
  end
end

-- Open the review of a task. If Lane answered your notes, only what changed
-- since you sent them (s in the file list switches to the whole task).
function M.review_task(t)
  require("lazy").load({ plugins = { "diffview.nvim" } })
  local core = require("review.core")
  local r = { base = t.base, base_label = t.base_label, branch = t.branch, path = t.path, repo = t.repo, title = t.info.title }
  if t.state == "answered" then core.since_review(r) end
  core.open_diff(r, true)
end

-- ---------------------------------------------------------------------------
-- Tasks sidebar (<leader>rt): the Inbox as a narrow list on the left.
-- ---------------------------------------------------------------------------

local SB = { buf = nil, win = nil, line_task = {} }
local SNS = vim.api.nvim_create_namespace("lane_tasks_sidebar")

local function sidebar_draw()
  if not (SB.buf and vim.api.nvim_buf_is_valid(SB.buf)) then return end
  local tasks = M.collect()
  local width = SB.win and vim.api.nvim_win_is_valid(SB.win) and vim.api.nvim_win_get_width(SB.win) or 42
  local lines, marks, lt = {}, {}, {}
  local function add(text, hls, task)
    table.insert(lines, text)
    if task then lt[#lines] = task end
    for _, h in ipairs(hls or {}) do table.insert(marks, { #lines - 1, h[1], h[2], h[3] }) end
  end
  local head = " LANE TASKS"
  local hint = "⏎ R L q "
  add(head .. string.rep(" ", math.max(width - #head - vim.fn.strdisplaywidth(hint), 1)) .. hint, { { 0, #head, "InboxTitle" }, { #head, -1, "InboxDim" } })
  local section
  for _, t in ipairs(tasks) do
    if t.state ~= section then
      section = t.state
      local st = state_of[t.state]
      add("")
      local h = " " .. st.label
      local n = 0
      for _, x in ipairs(tasks) do if x.state == t.state then n = n + 1 end end
      add(h .. "  " .. n, { { 0, #h, "InboxRepo" }, { #h, #h + 2 + #tostring(n), "InboxDim" } })
    end
    local st = state_of[t.state]
    local title = "  ● " .. pad(t.info.title or t.branch, width - 5)
    add(title, { { 2, 5, st.hl }, { 5, #title, "InboxTaskTitle" } }, t)
    local repo = vim.fn.fnamemodify(t.repo, ":t"):gsub("^" .. vim.pesc(vim.env.LANE_REPO_PREFIX or ""), "")
    local sub = "    " .. repo .. " · " .. t.age
    if t.open_notes > 0 then sub = sub .. " · ✎ " .. t.open_notes end
    add(sub, { { 0, #sub, "InboxDim" } }, t)
  end
  if #tasks == 0 then add("  No Lane tasks.", { { 0, 16, "InboxDim" } }) end
  SB.line_task = lt
  vim.bo[SB.buf].modifiable = true
  vim.api.nvim_buf_set_lines(SB.buf, 0, -1, false, lines)
  vim.bo[SB.buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(SB.buf, SNS, 0, -1)
  for _, m in ipairs(marks) do
    local e = m[3] == -1 and #lines[m[1] + 1] or m[3]
    pcall(vim.api.nvim_buf_set_extmark, SB.buf, SNS, m[1], m[2], { end_col = e, hl_group = m[4] })
  end
end

function M.sidebar_toggle()
  if SB.win and vim.api.nvim_win_is_valid(SB.win) then
    pcall(vim.api.nvim_win_close, SB.win, true)
    SB.win = nil
    return
  end
  if not (SB.buf and vim.api.nvim_buf_is_valid(SB.buf)) then
    SB.buf = vim.api.nvim_create_buf(false, true)
    vim.bo[SB.buf].bufhidden = "hide"
    vim.bo[SB.buf].filetype = "lanetasks"
    local function map(lhs, fn, desc) vim.keymap.set("n", lhs, fn, { buffer = SB.buf, nowait = true, desc = desc }) end
    map("<cr>", function()
      local t = SB.line_task[vim.fn.line(".")]
      if t then M.review_task(t) end
    end, "Review this task")
    map("R", sidebar_draw, "Refresh")
    map("L", function() M.open() end, "Open the full Inbox")
    map("q", M.sidebar_toggle, "Close")
  end
  vim.cmd("topleft vsplit")
  SB.win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(SB.win, SB.buf)
  vim.api.nvim_win_set_width(SB.win, 42)
  local wo = vim.wo[SB.win]
  wo.number, wo.relativenumber, wo.signcolumn, wo.statuscolumn, wo.foldcolumn = false, false, "no", "", "0"
  wo.wrap, wo.list, wo.cursorline, wo.winfixwidth, wo.spell = false, false, true, true, false
  vim.bo[SB.buf].modifiable = true
  vim.api.nvim_buf_set_lines(SB.buf, 0, -1, false, { " LANE TASKS", "", "  Loading…" })
  vim.bo[SB.buf].modifiable = false
  vim.schedule(function()
    sidebar_draw()
    for l = 1, vim.api.nvim_buf_line_count(SB.buf) do
      if SB.line_task[l] then pcall(vim.api.nvim_win_set_cursor, SB.win, { l, 4 }); break end
    end
  end)
end

function M.open()
  vim.cmd("tabnew")
  local buf = vim.api.nvim_get_current_buf()
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "laneinbox"
  vim.bo[buf].buflisted = false -- not a file tab
  pcall(vim.api.nvim_buf_set_name, buf, "Lane Inbox")
  local wo = vim.wo[0]
  wo.number, wo.relativenumber, wo.signcolumn, wo.cursorline = false, false, "no", true
  wo.wrap, wo.spell, wo.statuscolumn, wo.foldcolumn, wo.list = false, false, "", "0", false

  vim.api.nvim_buf_set_lines(buf, 0, -1, false, { "", "  Loading Lane tasks…" })
  vim.bo[buf].modifiable = false
  vim.cmd.redraw()

  local line_task = {}
  local function refresh()
    local tasks = M.collect()
    line_task = draw(buf, tasks)
    P.task = nil
    -- Put the cursor on the first task.
    for l = 1, vim.api.nvim_buf_line_count(buf) do
      if line_task[l] then
        if vim.fn.line(".") < l then vim.api.nvim_win_set_cursor(0, { l, 4 }) end
        break
      end
    end
  end
  -- Preview on the right if the screen is wide enough (P toggles it).
  if vim.o.columns >= 140 then preview_open() end
  refresh()
  preview_show(line_task[vim.fn.line(".")])
  vim.api.nvim_create_autocmd("CursorMoved", {
    buffer = buf,
    callback = function() preview_show(line_task[vim.fn.line(".")]) end,
  })

  local function with_task(fn)
    return function()
      local t = line_task[vim.fn.line(".")]
      if t then fn(t) end
    end
  end
  local function map(lhs, fn, desc) vim.keymap.set("n", lhs, fn, { buffer = buf, desc = desc, nowait = true }) end

  map("<cr>", with_task(M.review_task), "Review this task")
  map("P", preview_toggle, "Preview pane on / off")
  map("c", with_task(function(t)
    require("lazy").load({ plugins = { "diffview.nvim" } })
    vim.cmd("DiffviewFileHistory -C" .. vim.fn.fnameescape(t.path) .. " --range=" .. t.base .. ".." .. t.branch)
  end), "Commits of this task")
  map("t", with_task(function(t)
    local cmd
    if vim.fn.executable(t.path .. "/.venv/bin/python") == 1 then
      cmd = ".venv/bin/python -m pytest -q -m 'not integration'"
    elseif vim.fn.filereadable(t.path .. "/package.json") == 1 then
      cmd = "npx vitest run"
    end
    if not cmd then return vim.notify("No test command found for this task", vim.log.levels.WARN) end
    Snacks.terminal(cmd, { cwd = t.path, win = { position = "bottom", height = 0.35 }, interactive = false })
  end), "Run the task's tests")
  map("p", with_task(function(t)
    -- gh asks before it pushes or creates anything. The base is the task's
    -- base_ref branch (not the task start commit that the review diff uses).
    Snacks.terminal({ "gh", "pr", "create", "--base", lane.pr_base(t.path), "--head", t.branch }, { cwd = t.path, win = { position = "bottom", height = 0.4 } })
  end), "Create a PR (gh asks first)")
  map("n", with_task(function(t)
    local p = lane.notes_path(t.branch, t.path)
    if p and vim.fn.filereadable(p) == 1 then
      vim.cmd("tabnew " .. vim.fn.fnameescape(p))
    else
      vim.notify("No review notes for this task yet")
    end
  end), "Open review notes")
  map("R", refresh, "Refresh")
  map("q", "<cmd>tabclose<cr>", "Close")
  -- j / k jump from task to task.
  local function jump(dir)
    return function()
      local l = vim.fn.line(".")
      local cur = line_task[l]
      local n = vim.api.nvim_buf_line_count(buf)
      l = l + dir
      while l >= 1 and l <= n do
        if line_task[l] and line_task[l] ~= cur and (dir > 0 or line_task[l - 1] ~= line_task[l]) then
          return vim.api.nvim_win_set_cursor(0, { l, 4 })
        end
        l = l + dir
      end
    end
  end
  map("j", jump(1), "Next task")
  map("k", jump(-1), "Previous task")

  -- Refresh when you come back to the inbox tab.
  vim.api.nvim_create_autocmd("BufEnter", { buffer = buf, callback = function() pcall(refresh) end })
end

return M
