-- Review a branch (a Lane task worktree) without a checkout. Used by
-- plugins/diffview.lua (keys) and review/inbox.lua.
--
-- Base branch: Lane's task.yaml base_ref first. Without a task.yaml, the
-- candidate that the branch has the fewest commits on top of.
-- Diffs use the merge base (base...branch), so only the task's changes show.
local lane = require("review.lane")

local M = {}

-- Base candidates when there is no task.yaml, in order of preference on a tie.
-- A local branch is used if it exists, else origin/<name>.
M.BASE_CANDIDATES = { "dev", "develop", "staging", "main", "master" }

local function git(args)
  local out = vim.fn.systemlist(vim.list_extend({ "git" }, args))
  return vim.v.shell_error == 0 and out or nil
end

-- Run many git commands (in the current folder) in parallel.
-- Returns one result per command: a list of lines, or false.
local function git_many(arglists)
  local jobs, res = {}, {}
  for i, args in ipairs(arglists) do
    jobs[i] = vim.system(vim.list_extend({ "git" }, args), { text = true })
  end
  for i, job in ipairs(jobs) do
    local r = job:wait()
    res[i] = r.code == 0 and vim.split(vim.trim(r.stdout or ""), "\n") or false
  end
  return res
end

local function view() return require("diffview.lib").get_current_view() end

-- The folder for git and review files of a review: its worktree, else its repo.
local function rcwd(r) return r and (r.path or r.repo) or nil end

-- ---------------------------------------------------------------------------
-- Base detection and the branch picker
-- ---------------------------------------------------------------------------

function M.base_refs()
  local cmds = {}
  for _, name in ipairs(M.BASE_CANDIDATES) do
    table.insert(cmds, { "rev-parse", "--verify", "--quiet", name .. "^{commit}" })
    table.insert(cmds, { "rev-parse", "--verify", "--quiet", "origin/" .. name .. "^{commit}" })
  end
  local res = git_many(cmds)
  local refs = {}
  for i, name in ipairs(M.BASE_CANDIDATES) do
    if res[2 * i - 1] then
      table.insert(refs, name)
    elseif res[2 * i] then
      table.insert(refs, "origin/" .. name)
    end
  end
  return refs
end

-- For each branch, the base with the fewest commits between it and the branch.
-- On a tie, the base with fewer commits that the branch does not have wins.
local function detect_bases(branches, bases)
  local cmds = {}
  for _, b in ipairs(branches) do
    for _, base in ipairs(bases) do
      table.insert(cmds, { "rev-list", "--left-right", "--count", base .. "..." .. b })
    end
  end
  local res = git_many(cmds)
  local out = {}
  for bi, b in ipairs(branches) do
    local best, best_n, best_m
    for ci, base in ipairs(bases) do
      local r = res[(bi - 1) * #bases + ci]
      local m, n = (r and r[1] or ""):match("^(%d+)%s+(%d+)$")
      m, n = tonumber(m), tonumber(n)
      if n and (not best_n or n < best_n or (n == best_n and m < best_m)) then
        best, best_n, best_m = base, n, m
      end
    end
    out[b] = best or bases[1]
  end
  return out
end

local function build_preview(item)
  local res = git_many({
    { "log", "--format=%h %s (%cr)", item.base .. ".." .. item.branch },
    { "diff", "--stat", item.base .. "..." .. item.branch },
  })
  local lines = {}
  if item.title then vim.list_extend(lines, { "Task:     " .. item.title }) end
  vim.list_extend(lines, {
    "Branch:   " .. item.branch,
    "Base:     " .. item.base_label .. (item.base_from_lane and "  (where the task started)" or "  (guessed)"),
    "Worktree: " .. (item.path or "-"),
    "",
    "Commits:",
  })
  vim.list_extend(lines, res[1] or {})
  vim.list_extend(lines, { "", "Files changed vs " .. item.base .. ":" })
  vim.list_extend(lines, res[2] or {})
  return table.concat(lines, "\n")
end

local function is_base_name(b)
  return vim.tbl_contains(M.BASE_CANDIDATES, b)
end

-- One item per worktree branch (Lane tasks). If there are no extra
-- worktrees, fall back to all local branches.
function M.collect_items(bases)
  local branches = {}
  local lines = git({ "worktree", "list", "--porcelain" })
  if not lines then return nil end
  local path
  for _, l in ipairs(lines) do
    if l:match("^worktree ") then path = l:sub(10) end
    local b = l:match("^branch refs/heads/(.+)$")
    if b and not is_base_name(b) then table.insert(branches, { branch = b, path = path }) end
  end
  if #branches == 0 then
    for _, b in ipairs(git({ "for-each-ref", "--format=%(refname:short)", "refs/heads/" }) or {}) do
      if not is_base_name(b) then table.insert(branches, { branch = b }) end
    end
  end

  local info = {}
  local refs = git({ "for-each-ref", "--format=%(refname:short)%09%(committerdate:unix)%09%(committerdate:relative)%09%(subject)", "refs/heads/" }) or {}
  for _, l in ipairs(refs) do
    local name, ts, age, subject = l:match("^([^\t]*)\t([^\t]*)\t([^\t]*)\t(.*)$")
    if name then info[name] = { ts = tonumber(ts) or 0, age = age, subject = subject } end
  end

  -- Lane tasks: where each task started, all worktrees in parallel.
  local lane_bases, tasks = lane.task_bases(branches)
  -- Other branches: guess the base (fewest commits between).
  local guess = {}
  for i, it in ipairs(branches) do
    if not lane_bases[i] then table.insert(guess, it.branch) end
  end
  local base_of = #guess > 0 and detect_bases(guess, bases) or {}

  local items = {}
  for idx, it in ipairs(branches) do
    local i = info[it.branch] or { ts = 0, age = "", subject = "" }
    local task = tasks[idx]
    local lb = lane_bases[idx]
    local lane_base, label = lb and lb[1], lb and lb[2]
    local base = lane_base or base_of[it.branch] or bases[1]
    table.insert(items, {
      branch = it.branch,
      path = it.path,
      base = base,
      base_from_lane = lane_base ~= nil,
      base_label = label or base,
      title = task and task.title,
      age = i.age,
      subject = i.subject,
      ts = i.ts,
      text = it.branch .. " " .. (task and task.title or "") .. " " .. i.subject .. " " .. base,
    })
  end
  table.sort(items, function(a, b) return a.ts > b.ts end)
  return items
end

local function choose_base(branch, on_base)
  local choices, seen = {}, {}
  for _, r in ipairs(vim.list_extend(M.base_refs(), git({ "for-each-ref", "--format=%(refname:short)", "refs/heads/" }) or {})) do
    if r ~= branch and not seen[r] then
      seen[r] = true
      table.insert(choices, r)
    end
  end
  vim.ui.select(choices, { prompt = "Base for " .. branch }, function(b)
    if b then on_base(b) end
  end)
end

-- on_pick(item, base, all_files)
function M.pick_branch(on_pick)
  if not git({ "rev-parse", "--git-dir" }) then
    vim.notify("Not a git repository", vim.log.levels.ERROR)
    return
  end
  local bases = M.base_refs()
  if #bases == 0 then
    vim.notify("No base branch found. Edit BASE_CANDIDATES in review/core.lua", vim.log.levels.ERROR)
    return
  end
  local items = M.collect_items(bases)
  if not items or #items == 0 then
    vim.notify("No branches to review", vim.log.levels.WARN)
    return
  end

  if not (_G.Snacks and Snacks.picker) then
    vim.ui.select(items, {
      prompt = "Review branch",
      format_item = function(i) return (i.title or i.branch) .. "  [" .. i.base_label .. "]  (" .. i.age .. ")" end,
    }, function(i) if i then on_pick(i, i.base, false) end end)
    return
  end

  local function later(picker, fn)
    picker:close()
    vim.schedule(fn)
  end

  Snacks.picker.pick({
    title = "Review  (<CR> code only, <C-a> all files, <C-b> choose base)",
    items = items,
    preview = function(ctx)
      local i = ctx.item
      i.preview = i.preview or { ft = "git", text = build_preview(i) }
      return require("snacks.picker.preview").preview(ctx)
    end,
    format = function(i)
      return {
        { i.title and (i.title .. "  ") or "", "SnacksPickerBold" },
        { i.branch, "SnacksPickerLabel" },
        { "  ← " .. i.base_label, i.base_from_lane and "SnacksPickerSpecial" or "SnacksPickerComment" },
        { "  " .. i.age, "SnacksPickerComment" },
      }
    end,
    confirm = function(picker, i)
      later(picker, function() if i then on_pick(i, i.base, false) end end)
    end,
    actions = {
      all_files = function(picker, i)
        later(picker, function() if i then on_pick(i, i.base, true) end end)
      end,
      choose_base = function(picker, i)
        later(picker, function()
          if i then choose_base(i.branch, function(base) i.base_label = base; on_pick(i, base, false) end) end
        end)
      end,
    },
    win = {
      input = {
        keys = {
          ["<c-b>"] = { "choose_base", mode = { "n", "i" } },
          ["<c-a>"] = { "all_files", mode = { "n", "i" } },
        },
      },
      list = { keys = { ["<c-b>"] = "choose_base", ["<c-a>"] = "all_files" } },
    },
  })
end

-- ---------------------------------------------------------------------------
-- Open, reload, filter, commit by commit
-- ---------------------------------------------------------------------------

local CODE_ONLY_ARGS = vim.tbl_map(function(p) return ":(exclude)" .. p end, lane.PAPERWORK)

-- Diffview refreshes only when the git index changes or when you save in Neovim.
-- Lane edits files on disk without "git add". This checks the worktree every
-- 2 seconds while the review tab is visible, and refreshes if anything changed.
local WATCH_MS = 2000

local function watch_worktree(v, path)
  local timer, last, busy = vim.uv.new_timer(), nil, false
  local function stop()
    if not timer:is_closing() then timer:stop(); timer:close() end
  end
  timer:start(WATCH_MS, WATCH_MS, vim.schedule_wrap(function()
    if not vim.tbl_contains(require("diffview.lib").views, v) then return stop() end
    if busy or not v:is_cur_tabpage() then return end
    busy = true
    vim.system({ "git", "--no-optional-locks", "-C", path, "status", "--porcelain=v1", "-z", "-uno" }, { text = true }, function(st)
      vim.system({ "git", "-C", path, "rev-parse", "HEAD" }, { text = true }, function(head)
        local sig = { head.stdout or "", st.stdout or "" }
        for entry in (st.stdout or ""):gmatch("[^%z]+") do
          local s = vim.uv.fs_stat(path .. "/" .. entry:sub(4))
          if s then table.insert(sig, s.mtime.sec .. "." .. s.mtime.nsec .. ":" .. s.size) end
        end
        local now = table.concat(sig, "|")
        vim.schedule(function()
          busy = false
          if last and now ~= last and vim.tbl_contains(require("diffview.lib").views, v) then
            vim.cmd("checktime")
            if head.stdout and v.lane and last:sub(1, 40) ~= now:sub(1, 40) then
              M.load_commits(v.lane) -- Lane made a new commit
            end
            v:update_files()
          end
          last = now
        end)
      end)
    end)
  end))
end

local function has_worktree(r) return r.path and vim.fn.isdirectory(r.path) == 1 end

-- Lane's commits on the branch, oldest first: { sha, subject }.
function M.load_commits(r)
  local cwd = has_worktree(r) and r.path or r.repo or vim.fn.getcwd()
  local out = lane.git(cwd, { "log", "--reverse", "--format=%H%x09%s", r.base .. ".." .. r.branch }) or ""
  r.commits = {}
  for line in out:gmatch("[^\n]+") do
    local sha, subject = line:match("^(%x+)\t(.*)$")
    if sha then table.insert(r.commits, { sha = sha, subject = subject }) end
  end
  if r.commit and r.commit > #r.commits then r.commit = nil end
end

-- r = { base, branch, path?, filter?, commit? (index into r.commits) }
-- With a worktree, the NEW side shows the real files there (language server
-- works: gd, K, gr), including changes Lane did not commit yet.
-- With r.commit, only that one commit is shown.
function M.open_diff(r, code_only, selected_file)
  if not r.commits then M.load_commits(r) end
  if r.title == nil and has_worktree(r) then
    local t = lane.task_info(r.path)
    r.title, r.tests, r.flags = t and t.title or false, t and t.tests, t and t.flags
  end

  local cmd
  local c = r.commit and r.commits[r.commit]
  if c then
    cmd = "DiffviewOpen " .. c.sha .. "^.." .. c.sha
    if has_worktree(r) then cmd = cmd .. " -C" .. vim.fn.fnameescape(r.path) end
  elseif has_worktree(r) then
    cmd = "DiffviewOpen " .. r.base .. "...HEAD --imply-local -C" .. vim.fn.fnameescape(r.path)
  else
    cmd = "DiffviewOpen " .. r.base .. "..." .. r.branch
    if r.repo then cmd = cmd .. " -C" .. vim.fn.fnameescape(r.repo) end
  end
  if selected_file then cmd = cmd .. " --selected-file=" .. vim.fn.fnameescape(selected_file) end
  -- Path arguments: the filter, then the code-only excludes. The file list
  -- reads them back to show the state.
  local paths = {}
  if r.filter then
    paths = { ":(glob,icase)**/*" .. r.filter .. "*", ":(glob,icase)**/*" .. r.filter .. "*/**" }
  elseif code_only then
    paths = { "." }
  end
  if code_only then vim.list_extend(paths, CODE_ONLY_ARGS) end
  if #paths > 0 then
    cmd = cmd .. " -- " .. table.concat(vim.tbl_map(vim.fn.fnameescape, paths), " ")
  end
  vim.cmd(cmd)
  local v = view()
  if v then
    v.lane = r
    if v.panel and v.panel.render_data then
      if r.unread_only then v.panel:update_components() end
      v.panel:render(); v.panel:redraw()
    end
    if has_worktree(r) then watch_worktree(v, r.path) end
  end
end

local function is_code_only(v)
  for _, a in ipairs(v.path_args or {}) do
    if a:find(":(exclude)", 1, true) then return true end
  end
  return false
end

-- Close the review and open it again (newest commits, same file).
-- change(r, code_only) may change the review first; it returns the new code_only.
function M.reopen_with(change)
  local v = view()
  if not v or not v.lane then return end
  local r, code_only = vim.deepcopy(v.lane), is_code_only(v)
  local new = change and change(r, code_only)
  if new ~= nil then code_only = new end
  local file = v.panel and v.panel.cur_file and v.panel.cur_file.path
  vim.cmd("DiffviewClose")
  M.open_diff(r, code_only, file)
  return code_only
end

function M.reload()
  M.reopen_with(function(r) M.load_commits(r) end)
end

function M.toggle_code_only()
  local code_only = M.reopen_with(function(_, c) return not c end)
  vim.notify(code_only and "Code only (" .. table.concat(lane.PAPERWORK, ", ") .. " hidden)" or "All files")
end

function M.filter_files()
  local v = view()
  if not v or not v.lane then return end
  vim.ui.input({ prompt = "Filter files (empty = all): ", default = v.lane.filter or "" }, function(text)
    if text == nil then return end
    text = text:gsub("[%*%?%[%]%s\\]", "")
    M.reopen_with(function(r) r.filter = text ~= "" and text or nil end)
  end)
end

function M.clear_filter()
  local v = view()
  if v and v.lane and v.lane.filter then M.reopen_with(function(r) r.filter = nil end) end
end

-- Unread only (u in the file list): hide files you marked as read. The
-- setting stays when the review reloads. Files read later leave the list at once.
function M.toggle_unread()
  local v = view()
  if not (v and v.lane and v.panel) then return end
  v.lane.unread_only = not v.lane.unread_only
  v.panel:update_components()
  v.panel:render()
  v.panel:redraw()
  vim.notify(v.lane.unread_only and "Unread files only (u: all files)" or "All files")
end

-- "Since your review": change r so the diff starts at the branch head of the
-- moment you last sent notes. Returns false if no notes were sent yet.
function M.since_review(r)
  local sha = lane.sent_sha(r.branch, rcwd(r))
  if not sha then return false end
  r.since = { base = r.base, label = r.base_label }
  r.base, r.base_label = sha, "your review @ " .. sha:sub(1, 7)
  r.commits, r.commit = nil, nil
  return true
end

-- s in the file list: only what Lane changed since your last notes, and back.
function M.toggle_since_review()
  local v = view()
  if not (v and v.lane) then return end
  if not v.lane.since and not lane.sent_sha(v.lane.branch, rcwd(v.lane)) then
    return vim.notify("No notes were sent for this branch yet, so there is no earlier review.", vim.log.levels.WARN)
  end
  M.reopen_with(function(r)
    if r.since then
      r.base, r.base_label, r.since = r.since.base, r.since.label, nil
      r.commits, r.commit = nil, nil
    else
      M.since_review(r)
    end
  end)
  local r = view() and view().lane
  if r then vim.notify(r.since and "Only changes since your review" or "Whole task") end
end

-- w in the file list: hide or show changes that are only white space.
-- diffopt is global, so plugins/diffview.lua turns it off when the review closes.
function M.toggle_whitespace()
  local on = not vim.tbl_contains(vim.opt.diffopt:get(), "iwhiteall")
  if on then vim.opt.diffopt:append("iwhiteall") else vim.opt.diffopt:remove("iwhiteall") end
  vim.g.review_iwhite = on
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.wo[w].diff then vim.api.nvim_win_call(w, function() vim.cmd("diffupdate") end) end
  end
  local v = view()
  if v and v.panel then v.panel:render(); v.panel:redraw() end
  vim.notify(on and "White space changes hidden" or "White space changes shown")
end

-- Commit by commit: ] next, [ previous, A all commits together.
function M.step_commit(delta)
  local v = view()
  if not (v and v.lane and v.lane.commits and #v.lane.commits > 0) then return end
  local n = #v.lane.commits
  M.reopen_with(function(r)
    if delta == 0 then
      r.commit = nil
    elseif r.commit == nil then
      r.commit = delta > 0 and 1 or n
    else
      r.commit = math.max(1, math.min(n, r.commit + delta))
    end
  end)
  local r = view().lane
  if r.commit then
    vim.notify(("Commit %d/%d: %s"):format(r.commit, n, r.commits[r.commit].subject))
  else
    vim.notify("All " .. n .. " commits")
  end
end

-- ---------------------------------------------------------------------------
-- Files read (checkboxes)
-- ---------------------------------------------------------------------------

function M.toggle_read(from_panel)
  local v = view()
  if not (v and v.lane) then return end
  local file
  if from_panel then
    local item = v.panel:get_item_at_cursor()
    file = item and item.path and item.basename and item
  else
    file = v.panel.cur_file
  end
  if not file then return end
  local state = lane.read_state(v.lane.branch, rcwd(v.lane))
  local now_read = not lane.is_read(state, v.lane.path, file.path)
  lane.set_read(v.lane.branch, v.lane.path, file.path, now_read, rcwd(v.lane))
  if v.lane.unread_only then v.panel:update_components() end
  v.panel:render()
  v.panel:redraw()
  if not from_panel and now_read then
    require("diffview.actions").select_next_entry() -- read: go to the next file
  elseif from_panel and not v.lane.unread_only then
    vim.cmd("normal! j") -- (in unread-only mode the file left the list, so the cursor is already on the next one)
  end
end

-- "REVIEW 12/40 read · ✎ 3" for the status bar, or "" outside a review.
function M.status()
  local ok, lib = pcall(require, "diffview.lib")
  local v = ok and lib.get_current_view()
  if not (v and v.lane and v.panel and v.panel.files) then return "" end
  local state = lane.read_state(v.lane.branch, rcwd(v.lane))
  local total, nread = 0, 0
  for _, f in ipairs(v.panel.files.working or {}) do
    if lane.group_of(f.path) ~= "Docs & Lane" then
      total = total + 1
      if lane.is_read(state, v.lane.path, f.path) then nread = nread + 1 end
    end
  end
  local _, open = lane.notes(v.lane.branch, rcwd(v.lane))
  local s = ("REVIEW %d/%d read"):format(nread, total)
  if open > 0 then s = s .. " · ✎ " .. open end
  if v.lane.commit then s = s .. (" · commit %d/%d"):format(v.lane.commit, #v.lane.commits) end
  return s
end

-- ---------------------------------------------------------------------------
-- Review notes
-- ---------------------------------------------------------------------------

local NS = vim.api.nvim_create_namespace("review_notes")

-- Show the notes of this file at the end of their line: "✎ note text".
function M.show_notes(bufnr, side, path)
  local v = view()
  if not (v and v.lane and vim.api.nvim_buf_is_valid(bufnr)) then return end
  vim.api.nvim_buf_clear_namespace(bufnr, NS, 0, -1)
  local nlines = vim.api.nvim_buf_line_count(bufnr)
  for _, n in ipairs((lane.notes(v.lane.branch, rcwd(v.lane)))) do
    if n.path == path and n.line and n.old == (side == "a") and n.line <= nlines then
      local text = #n.text > 70 and (n.text:sub(1, 69) .. "…") or n.text
      vim.api.nvim_buf_set_extmark(bufnr, NS, n.line - 1, 0, {
        virt_text = {
          { "  " },
          { n.done and " ✓ " or " ✎ ", n.done and "ReviewNoteDoneIcon" or "ReviewNoteIcon" },
          { " " .. text .. " ", n.done and "ReviewNoteDone" or "ReviewNoteText" },
        },
        virt_text_pos = "eol",
        hl_mode = "combine",
      })
    end
  end
end

function M.clear_notes_marks()
  for _, b in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_valid(b) then vim.api.nvim_buf_clear_namespace(b, NS, 0, -1) end
  end
end

function M.add_note()
  local v = view()
  if not (v and v.lane) then
    vim.notify("Open a branch review first (<leader>gR)", vim.log.levels.WARN)
    return
  end
  local base, branch = v.lane.base, v.lane.branch

  local win, layout = vim.api.nvim_get_current_win(), v.cur_layout
  local side, file
  if layout and layout.b and layout.b.id == win then
    side, file = "new", layout.b.file.path
  elseif layout and layout.a and layout.a.id == win then
    side, file = "old", layout.a.file.path
  else
    file = v.panel and v.panel.cur_file and v.panel.cur_file.path
  end
  if not file then return end

  local loc, code = "`" .. file .. "`", nil
  local bufnr = vim.api.nvim_get_current_buf()
  if side then
    local mode = vim.fn.mode()
    local l1, l2 = vim.fn.line("."), vim.fn.line(".")
    if mode == "v" or mode == "V" or mode == "\22" then
      l1, l2 = math.min(vim.fn.line("v"), l2), math.max(vim.fn.line("v"), l2)
      vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false)
    end
    code = vim.api.nvim_buf_get_lines(0, l1 - 1, l2, false)
    loc = "`" .. file .. ":" .. l1 .. (l2 > l1 and ("-" .. l2) or "") .. "`"
      .. (side == "old" and " (old code, before the change)" or "")
  end

  vim.ui.input({ prompt = "Review note for " .. loc:gsub("`", "") .. ": " }, function(text)
    if not text or vim.trim(text) == "" then return end
    local path = lane.notes_path(branch, rcwd(v.lane))
    if not path then return end
    vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p")
    local out = {}
    if vim.fn.filereadable(path) == 0 then
      vim.list_extend(out, {
        "# Review notes: " .. branch,
        "",
        "Base: `" .. base .. "`. Please address each note below.",
        "Change the code, or reply under the note if you disagree.",
        "",
      })
    end
    table.insert(out, "- [ ] " .. loc .. ": " .. vim.trim(text))
    if code and #code > 0 then
      local ft = vim.filetype.match({ filename = file }) or ""
      table.insert(out, "  ```" .. ft)
      for _, l in ipairs(code) do table.insert(out, "  " .. l) end
      table.insert(out, "  ```")
    end
    table.insert(out, "")
    vim.fn.writefile(out, path, "a")
    local _, open = lane.notes(branch, rcwd(v.lane))
    vim.notify("Note saved (" .. open .. " open notes for this branch)")
    if side then M.show_notes(bufnr, side == "old" and "a" or "b", file) end
    if v.panel then v.panel:render(); v.panel:redraw() end
  end)
end

local function notes_or_warn()
  local v = view()
  if not (v and v.lane) then
    vim.notify("Open a branch review first (<leader>gR)", vim.log.levels.WARN)
    return nil
  end
  local path = lane.notes_path(v.lane.branch, rcwd(v.lane))
  if not path or vim.fn.filereadable(path) == 0 then
    vim.notify("No review notes for " .. v.lane.branch .. " yet", vim.log.levels.WARN)
    return nil
  end
  return path, v.lane.branch, rcwd(v.lane)
end

-- The notes list at the bottom of the review (review/notes.lua). e there opens the raw file.
function M.open_notes()
  local v = view()
  if not (v and v.lane) then
    return vim.notify("Open a branch review first (<leader>gR)", vim.log.levels.WARN)
  end
  require("review.notes").toggle()
end

function M.copy_notes()
  local path, branch, cwd = notes_or_warn()
  if not path then return end
  vim.fn.setreg("+", table.concat(vim.fn.readfile(path), "\n"))
  lane.mark_sent(branch, cwd)
  vim.notify("Review notes copied. Paste them to Lane.")
end

-- Send the open notes to Lane: start Claude in the task worktree with the notes.
-- Lane has no command that takes review notes, so Claude gets them as its first
-- message and follows the repo's Lane rules from there. In tmux it opens a new
-- window ("fix:<task>"), else a terminal split in Neovim.
function M.send_notes()
  local path, branch, cwd = notes_or_warn()
  if not path then return end
  local v = view()
  local wt = v.lane.path
  if not (wt and vim.fn.isdirectory(wt) == 1) then
    M.copy_notes()
    return vim.notify("This branch has no worktree, so the notes were copied instead.", vim.log.levels.WARN)
  end
  local open = {}
  for _, n in ipairs(lane.notes(branch, cwd)) do
    if not n.done then
      table.insert(open, ("- %s:%s%s%s — %s"):format(n.path, n.line, n.line2 and n.line2 ~= n.line and ("-" .. n.line2) or "", n.old and " (old code)" or "", n.text))
    end
  end
  if #open == 0 then return vim.notify("All notes are done. Nothing to send.") end
  local id = vim.fn.fnamemodify(wt, ":t")
  local prompt = table.concat({
    "A human reviewed task " .. id .. " (branch " .. branch .. ") and left these notes.",
    "Fix each note in this worktree, following this repo's Lane rules (run `lane` first to see the state).",
    "Commit the fixes on this branch. When done, list each note with what you changed.",
    "",
    table.concat(open, "\n"),
  }, "\n")
  if vim.env.TMUX then
    vim.system({ "tmux", "new-window", "-n", "fix:" .. id:sub(1, 20), "-c", wt, "claude", prompt })
  else
    Snacks.terminal({ "claude", prompt }, { cwd = wt, win = { position = "right", width = 0.4 } })
  end
  lane.mark_sent(branch, cwd)
  vim.notify(#open .. " notes sent to Claude in " .. id .. (vim.env.TMUX and " (tmux window fix:…)" or ""))
end

-- Open a PR for the reviewed branch. The text comes from the task title, the
-- behavior spec, and the test results. Asks before anything is created.
function M.open_pr()
  local v = view()
  if not (v and v.lane) then return vim.notify("Open a branch review first (<leader>gR)", vim.log.levels.WARN) end
  local r = v.lane
  local wt = r.path or r.repo
  local status = M.status()
  local nread, total = status:match("(%d+)/(%d+) read")
  local _, open = lane.notes(r.branch, rcwd(r))
  local warn = {}
  if nread and nread ~= total then table.insert(warn, (total - nread) .. " files not read") end
  if open > 0 then table.insert(warn, open .. " open notes") end

  local base = r.path and lane.pr_base(r.path) or (r.base or "dev"):gsub("^origin/", "")
  local info = r.path and lane.task_info(r.path) or {}
  local title = r.title or info.title or r.branch
  local body = { "## Summary", "", title, "" }
  local spec = info.dir and lane.read_file(info.dir .. "/behavior-spec.md")
  if spec then
    local lines = vim.split(spec, "\n")
    table.insert(body, "### Behavior spec (start)")
    table.insert(body, "")
    for i = 1, math.min(#lines, 40) do table.insert(body, lines[i]) end
    table.insert(body, "")
  end
  table.insert(body, "## Tests")
  table.insert(body, "")
  if info.tests then
    table.insert(body, (info.tests.failed or 0) > 0 and ("✗ " .. info.tests.failed .. " failed") or ("✓ " .. (info.tests.passed or "?") .. " passed"))
  else
    table.insert(body, "See verification.md")
  end
  table.insert(body, "")
  table.insert(body, "## Review")
  table.insert(body, "")
  table.insert(body, ("Reviewed file by file: %s/%s files read, %d open notes."):format(nread or "?", total or "?", open))
  local file = vim.fn.tempname() .. ".md"
  vim.fn.writefile(body, file)

  local msg = ("Create a PR?\n\n  %s → %s\n  %s%s"):format(r.branch, base, title,
    #warn > 0 and ("\n\n  Warning: " .. table.concat(warn, ", ")) or "")
  -- "Edit in browser" opens GitHub's PR page with the text filled in; you submit it there.
  local choice = vim.fn.confirm(msg, "&Create PR\n&Edit in browser\n&Cancel", 3)
  if choice == 1 or choice == 2 then
    local cmd = { "gh", "pr", "create", "--base", base, "--head", r.branch, "--title", title, "--body-file", file }
    if choice == 2 then table.insert(cmd, "--web") end
    Snacks.terminal(cmd, { cwd = wt, win = { position = "bottom", height = 0.35 } })
  end
end

-- ---------------------------------------------------------------------------
-- Moving around
-- ---------------------------------------------------------------------------

function M.focus_new_side()
  local v = view()
  local b = v and v.cur_layout and v.cur_layout.b
  if b and b.id and vim.api.nvim_win_is_valid(b.id) then vim.api.nvim_set_current_win(b.id) end
end

function M.open_and_focus()
  if vim.api.nvim_get_current_line():find("⌕", 1, true) then return M.filter_files() end
  require("diffview.actions").select_entry()
  vim.defer_fn(M.focus_new_side, 50)
end

function M.search_files()
  local v = view()
  if not v or not v.files then return end
  local items = {}
  for _, f in v.files:iter() do
    table.insert(items, { text = f.path, path = f.path, status = f.status or "" })
  end
  Snacks.picker.pick({
    title = "Files in this review",
    items = items,
    layout = { preset = "select" },
    format = function(i)
      local hl = ({ A = "DiagnosticOk", M = "DiagnosticWarn", D = "DiagnosticError" })[i.status] or "Comment"
      return { { i.status .. " ", hl }, { i.path } }
    end,
    confirm = function(picker, i)
      picker:close()
      if not i then return end
      vim.schedule(function()
        v:set_file_by_path(i.path)
        vim.defer_fn(M.focus_new_side, 50)
      end)
    end,
  })
end

-- ---------------------------------------------------------------------------
-- Hunk counter in the winbar: "Hunk 3/17"
-- ---------------------------------------------------------------------------

local hunk_cache = {}

local function hunk_starts(win)
  local buf = vim.api.nvim_win_get_buf(win)
  local key = buf .. ":" .. vim.api.nvim_buf_get_changedtick(buf)
  if hunk_cache[win] and hunk_cache[win].key == key then return hunk_cache[win].starts end
  local starts = {}
  vim.api.nvim_win_call(win, function()
    local prev = false
    for l = 1, vim.api.nvim_buf_line_count(buf) do
      local changed = vim.fn.diff_hlID(l, 1) ~= 0
      if (changed and not prev) or (not changed and vim.fn.diff_filler(l) > 0) then
        table.insert(starts, l)
      end
      prev = changed
    end
  end)
  hunk_cache[win] = { key = key, starts = starts }
  return starts
end

function _G.ReviewHunk()
  local win = vim.g.statusline_winid or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) or not vim.wo[win].diff then return "" end
  local starts = hunk_starts(win)
  if #starts == 0 then return "" end
  local cur = vim.api.nvim_win_get_cursor(win)[1]
  local idx = 0
  for i, s in ipairs(starts) do if s <= cur then idx = i end end
  return ("%%#ReviewHud#hunk %d/%d %%*"):format(math.max(idx, 1), #starts)
end

return M
