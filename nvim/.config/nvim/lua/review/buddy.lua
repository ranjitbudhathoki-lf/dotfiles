-- Review Buddy: Claude explains the change under the cursor, lists risks,
-- answers questions, and quizzes you, so you understand the code before you
-- mark a file as read.
--
-- It runs `claude -p` with NO tools (it cannot read or change files). It gets:
-- the diff hunk under the cursor (or the selected lines), the file path, and the
-- start of Lane's behavior-spec.md for the task. Each call uses your Claude usage.
--
--   <leader>re  explain (normal: hunk under cursor, visual: selected lines)
--   <leader>rq  quiz: 2 questions; answer with a / b / c
--   <leader>r?  ask your own question about this change
local lane = require("review.lane")

local M = {}
local SPEC_MAX = 6000
-- Model for the Buddy. "sonnet" answers in about 10-15 s. Use "opus" for deeper answers.
M.MODEL = "sonnet"
local DIFF_MAX = 12000

local SYSTEM = table.concat({
  "You help a developer review code that an AI agent (Lane) wrote.",
  "Write in Simplified Technical English: short sentences, one fact per sentence, active voice.",
  "Be concrete. Name the exact variables and lines. Do not praise the code.",
  "If the change does not match the spec, say so first.",
}, " ")

-- ---------------------------------------------------------------------------
-- Context: the hunk under the cursor
-- ---------------------------------------------------------------------------

local function parse_hunks(diff)
  local hunks, cur = {}, nil
  for line in (diff .. "\n"):gmatch("([^\n]*)\n") do
    local a, b, c, d = line:match("^@@ %-(%d+),?(%d*) %+(%d+),?(%d*) @@")
    if a then
      cur = { old = tonumber(a), oldn = tonumber(b ~= "" and b or 1), new = tonumber(c), newn = tonumber(d ~= "" and d or 1), lines = { line } }
      table.insert(hunks, cur)
    elseif cur and not line:match("^diff %-%-git") then
      table.insert(cur.lines, line)
    elseif line:match("^diff %-%-git") then
      cur = nil
    end
  end
  return hunks
end

local function context()
  local v = require("diffview.lib").get_current_view()
  if not (v and v.lane) then
    vim.notify("Open a branch review first (<leader>gR)", vim.log.levels.WARN)
    return nil
  end
  local r = v.lane
  local win = vim.api.nvim_get_current_win()
  local layout = v.cur_layout
  local side = (layout and layout.a and layout.a.id == win) and "a" or "b"
  local file = v.panel.cur_file and v.panel.cur_file.path
  if not file then return nil end

  local l1, l2 = vim.fn.line("."), vim.fn.line(".")
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    l1, l2 = math.min(vim.fn.line("v"), l2), math.max(vim.fn.line("v"), l2)
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false)
  end

  -- The diff of this file, the same way the review shows it.
  local cwd = r.path or r.repo or vim.fn.getcwd()
  local diff
  local c = r.commit and r.commits[r.commit]
  if c then
    diff = lane.git(cwd, { "show", "--format=", c.sha, "--", file })
  elseif r.path then
    local mb = lane.git(cwd, { "merge-base", r.base, "HEAD" })
    diff = mb and lane.git(cwd, { "diff", mb, "--", file }) -- includes uncommitted changes
  else
    diff = lane.git(cwd, { "diff", r.base .. "..." .. r.branch, "--", file })
  end
  diff = diff or ""

  local picked = {}
  for _, h in ipairs(parse_hunks(diff)) do
    local s, n = side == "a" and h.old or h.new, side == "a" and h.oldn or h.newn
    if s <= l2 and s + math.max(n, 1) - 1 >= l1 then table.insert(picked, table.concat(h.lines, "\n")) end
  end
  local hunk = #picked > 0 and table.concat(picked, "\n") or nil
  local where = "lines " .. l1 .. (l2 > l1 and ("-" .. l2) or "")
  if not hunk then
    -- The cursor is not on a change: send the whole diff of the file.
    hunk, where = diff, "whole file"
  end
  if #hunk > DIFF_MAX then hunk = hunk:sub(1, DIFF_MAX) .. "\n[diff cut]" end

  local spec = ""
  local dir = r.path and lane.task_dir(r.path)
  if dir then
    spec = lane.read_file(dir .. "/behavior-spec.md") or ""
    if #spec > SPEC_MAX then spec = spec:sub(1, SPEC_MAX) .. "\n[spec cut]" end
  end

  return {
    file = file, where = where, hunk = hunk, spec = spec, title = r.title or r.branch,
    -- Mark read later (quiz).
    review = v,
  }
end

local function prompt_header(ctx)
  local p = {
    "Task: " .. ctx.title,
    "File: " .. ctx.file .. " (" .. ctx.where .. ")",
    "",
    "Diff:",
    "```diff",
    ctx.hunk,
    "```",
  }
  if ctx.spec ~= "" then
    vim.list_extend(p, { "", "Task spec (behavior-spec.md, start):", "```markdown", ctx.spec, "```" })
  end
  return table.concat(p, "\n")
end

-- ---------------------------------------------------------------------------
-- Side window
-- ---------------------------------------------------------------------------

local state = { buf = nil, win = nil, docked = false, title = "" }

local function is_float(win) return vim.api.nvim_win_get_config(win).relative ~= "" end

-- The Buddy shows in a float on the right. Press d to dock it as a real split
-- (it then stays while you move around the diff), and d again to float it.
local function window(title)
  state.title = title or state.title
  if not (state.buf and vim.api.nvim_buf_is_valid(state.buf)) then
    state.buf = vim.api.nvim_create_buf(false, true)
    vim.bo[state.buf].filetype = "markdown"
    vim.bo[state.buf].bufhidden = "hide"
    for _, k in ipairs({ "q", "<Esc>" }) do
      vim.keymap.set("n", k, function() pcall(vim.api.nvim_win_close, state.win, true) end, { buffer = state.buf, nowait = true })
    end
    vim.keymap.set("n", "d", function()
      state.docked = not state.docked
      window()
    end, { buffer = state.buf, nowait = true, desc = "Dock / float the Buddy" })
  end
  local width = math.min(64, math.floor(vim.o.columns * 0.4))
  local valid = state.win and vim.api.nvim_win_is_valid(state.win)
  -- Switching between float and split: close the old window first.
  if valid and is_float(state.win) == state.docked then
    pcall(vim.api.nvim_win_close, state.win, true)
    valid = false
  end
  local label = " ✦ Review Buddy · " .. state.title .. " "
  if state.docked then
    if not valid then
      local back = vim.api.nvim_get_current_win()
      vim.cmd("botright vsplit")
      state.win = vim.api.nvim_get_current_win()
      vim.api.nvim_win_set_buf(state.win, state.buf)
      vim.api.nvim_win_set_width(state.win, width)
      if vim.api.nvim_win_is_valid(back) then vim.api.nvim_set_current_win(back) end
    end
    local wo = vim.wo[state.win]
    wo.number, wo.relativenumber, wo.signcolumn, wo.statuscolumn, wo.foldcolumn = false, false, "no", "", "0"
    wo.winfixwidth = true
    wo.winbar = "%#ReviewBuddyTitle#" .. label:gsub("%%", "%%%%") .. "%*%=%#ReviewHint#d float · q close %*"
  else
    local cfg = {
      relative = "editor", anchor = "NE", row = 1, col = vim.o.columns - 1,
      width = width, height = vim.o.lines - 5, border = "rounded",
      title = label, title_pos = "left", style = "minimal",
      footer = " d dock · q close ", footer_pos = "right",
    }
    if valid then
      vim.api.nvim_win_set_config(state.win, cfg)
    else
      state.win = vim.api.nvim_open_win(state.buf, false, cfg)
    end
    vim.wo[state.win].winhighlight = "NormalFloat:ReviewBuddyNormal,FloatBorder:ReviewBuddyBorder,FloatTitle:ReviewBuddyTitle,FloatFooter:ReviewHint"
  end
  local wo = vim.wo[state.win]
  wo.wrap, wo.linebreak, wo.conceallevel = true, true, 2
  return state.buf
end

local function set(lines)
  local buf = state.buf
  if not (buf and vim.api.nvim_buf_is_valid(buf)) then return end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, type(lines) == "string" and vim.split(lines, "\n") or lines)
  vim.bo[buf].modifiable = false
end

local function run(prompt, on_done)
  if vim.fn.executable("claude") ~= 1 then
    set({ "`claude` is not on PATH." })
    return
  end
  local started = vim.uv.hrtime()
  local spinner = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
  local i, done = 0, false
  local timer = vim.uv.new_timer()
  timer:start(0, 120, vim.schedule_wrap(function()
    if done then return end
    i = i % #spinner + 1
    set({ "", "  " .. spinner[i] .. " Claude is reading the change…", "", "  q / Esc closes this window." })
  end))
  vim.system(
    { "claude", "-p", "--model", M.MODEL, "--tools", "", "--no-session-persistence", "--system-prompt", SYSTEM },
    { stdin = prompt, text = true },
    vim.schedule_wrap(function(res)
      done = true
      timer:stop()
      timer:close()
      local secs = (vim.uv.hrtime() - started) / 1e9
      if res.code ~= 0 then
        set({ "Claude failed (exit " .. res.code .. "):", "", res.stderr or "" })
        return
      end
      on_done(vim.trim(res.stdout or ""), secs)
    end)
  )
end

-- ---------------------------------------------------------------------------
-- Commands
-- ---------------------------------------------------------------------------

function M.explain()
  local ctx = context()
  if not ctx then return end
  window("Explain")
  local prompt = prompt_header(ctx) .. "\n\n" .. table.concat({
    "Explain this change for the reviewer. Use these Markdown sections, each short:",
    "## What changed  (2-4 sentences)",
    "## Why  (link it to the spec, name the behavior or AC if you can)",
    "## Risks  (bullets; start each with 🔴, 🟡 or 🟢)",
    "## Check by hand  (1-3 bullets: what the reviewer should verify or test)",
    "Maximum 220 words.",
  }, "\n")
  run(prompt, function(out, secs)
    set(vim.split(out .. ("\n\n---\n*%s · %s · %.1f s · q closes*"):format(ctx.file, ctx.where, secs), "\n"))
  end)
end

function M.ask()
  local ctx = context()
  if not ctx then return end
  vim.ui.input({ prompt = "Ask about this change: " }, function(q)
    if not q or vim.trim(q) == "" then return end
    window("Ask")
    run(prompt_header(ctx) .. "\n\nQuestion from the reviewer: " .. q .. "\nAnswer in at most 150 words.", function(out, secs)
      set(vim.split("**Q:** " .. q .. "\n\n" .. out .. ("\n\n---\n*%.1f s · q closes*"):format(secs), "\n"))
    end)
  end)
end

-- Quiz: 2 multiple-choice questions about the behavior of the changed code.
function M.quiz()
  local ctx = context()
  if not ctx then return end
  local buf = window("Quiz")
  local prompt = prompt_header(ctx) .. "\n\n" .. table.concat({
    "Write 2 multiple-choice questions that check if the reviewer understands what this changed code DOES",
    "(behavior, edge cases, error paths). Not trivia about syntax. 3 options each, exactly one correct.",
    'Reply with JSON only, no code fence: {"questions":[{"q":"...","options":["...","...","..."],"answer":0,"why":"one sentence"}]}',
  }, "\n")
  run(prompt, function(out)
    local json = out:match("%b{}")
    local ok, data = pcall(vim.json.decode, json or "")
    if not (ok and type(data) == "table" and type(data.questions) == "table" and #data.questions > 0) then
      set(vim.split("Could not read the quiz. Claude said:\n\n" .. out, "\n"))
      return
    end
    local qs, idx, score, answered = data.questions, 1, 0, false
    local letters = { "a", "b", "c" }

    local function show(result)
      local q = qs[idx]
      local lines = { ("### Question %d of %d"):format(idx, #qs), "", q.q, "" }
      for i, o in ipairs(q.options) do
        local mark = "  " .. letters[i] .. ")"
        if result then
          if i - 1 == q.answer then mark = "  ✓ " .. letters[i] .. ")" elseif i == result then mark = "  ✗ " .. letters[i] .. ")" end
        end
        table.insert(lines, mark .. " " .. o)
      end
      table.insert(lines, "")
      if result then
        table.insert(lines, (result - 1 == q.answer and "**Correct.** " or "**Not quite.** ") .. (q.why or ""))
        table.insert(lines, "")
        table.insert(lines, idx < #qs and "*n  next question*" or ("**Score: " .. score .. "/" .. #qs .. ".**  *y  mark this file as read · q  close*"))
      else
        table.insert(lines, "*Press a, b or c.*")
      end
      set(lines)
    end

    for i, l in ipairs(letters) do
      vim.keymap.set("n", l, function()
        if answered then return end
        answered = true
        if i - 1 == qs[idx].answer then score = score + 1 end
        show(i)
      end, { buffer = buf, nowait = true })
    end
    vim.keymap.set("n", "n", function()
      if answered and idx < #qs then idx, answered = idx + 1, false; show() end
    end, { buffer = buf, nowait = true })
    vim.keymap.set("n", "y", function()
      if not (answered and idx == #qs) then return end
      pcall(vim.api.nvim_win_close, state.win, true)
      local v = ctx.review
      if v and v.lane then
        local st = lane.read_state(v.lane.branch, v.lane.path or v.lane.repo)
        if not lane.is_read(st, v.lane.path, ctx.file) then
          lane.set_read(v.lane.branch, v.lane.path, ctx.file, true, v.lane.path or v.lane.repo)
          v.panel:render(); v.panel:redraw()
          vim.notify("Marked as read: " .. ctx.file)
        end
      end
    end, { buffer = buf, nowait = true })
    show()
    vim.api.nvim_set_current_win(state.win) -- answer with the keys in this window
  end)
end

return M
