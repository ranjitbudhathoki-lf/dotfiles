-- Spec checklist for a branch review (<leader>rk). A split on the right lists
-- what the task must do, from its behavior spec, with a box to tick per item.
-- You check behaviors, not only changed lines.
--
--   SPEC  3/9 checked
--   ☑ B-1  GET /interviews/{id}
--       200 with the full Interview shape; another account → 404 …
--   ☐ B-2  GET /interviews
--
-- Keys in the list: x tick / untick, <CR> open the test for this behavior
-- (test_b1_*.py, *b1*.test.ts …), K show the full text, q close.
-- Items: each "## " section of behavior-spec.md; under an "Invariants" section,
-- each "- " line. Without a behavior spec: "- [ ]" lines of the feature docs.
-- Ticks are saved in <git common dir>/reviews/<branch>.spec.json.
local lane = require("review.lane")

local M = {}
local NS = vim.api.nvim_create_namespace("review_spec")

local function state_path(branch, cwd)
  local d = lane.reviews_dir(cwd)
  return d and (d .. "/" .. branch:gsub("[/\\]", "_") .. ".spec.json")
end

local function load(branch, cwd)
  local p = state_path(branch, cwd)
  local ok, t = pcall(vim.json.decode, p and lane.read_file(p) or "{}")
  return ok and type(t) == "table" and t or {}
end

local function save(branch, cwd, t)
  local p = state_path(branch, cwd)
  if not p then return end
  vim.fn.mkdir(vim.fn.fnamemodify(p, ":h"), "p")
  vim.fn.writefile({ vim.json.encode(t) }, p)
end

-- Items: { key, label, title, detail, full }
function M.items(worktree)
  local info = lane.task_info(worktree)
  if not info then return {} end
  local items = {}
  local text = lane.read_file(info.dir .. "/behavior-spec.md")
  if text then
    local cur, invariants
    for line in (text .. "\n"):gmatch("([^\n]*)\n") do
      local h = line:match("^##%s+(.+)$")
      if h then
        invariants = h:lower():find("invariant") ~= nil
        cur = nil
        if not invariants then
          -- "B-1 (tracer bullet): AC-1, AC-3 — GET /interviews/{id}"
          local label = h:match("^(B%-%d+)") or h:match("^([^:—]+)")
          local title = h:match("—%s*(.+)$") or h:match(":%s*(.+)$") or h
          cur = { key = h, label = vim.trim(label or h), title = vim.trim(title), detail = "", full = { h } }
          table.insert(items, cur)
        end
      elseif invariants and line:match("^%-%s+") then
        local body = line:gsub("^%-%s+", "")
        local label = body:match("^([%w%-]+)") or "inv"
        table.insert(items, { key = body:sub(1, 60), label = label, title = body:gsub("^[%w%-]+%s*%b[]%s*:%s*", ""):gsub("^[%w%-]+:%s*", ""), detail = "", full = { body } })
      elseif cur and line ~= "" then
        table.insert(cur.full, line)
        local t = line:match("^%-%s*Then:%s*(.+)$")
        if t then cur.detail = t end
      end
    end
  end
  if #items == 0 then
    local feature = vim.fn.fnamemodify(info.dir, ":h:h")
    for _, f in ipairs(vim.fn.glob(feature .. "/*.md", false, true)) do
      for line in ((lane.read_file(f) or "") .. "\n"):gmatch("([^\n]*)\n") do
        local t = line:match("^%s*[-*]%s+%[[ xX]%]%s+(.+)$")
        if t then table.insert(items, { key = t:sub(1, 80), label = "•", title = t, detail = "", full = { t } }) end
      end
    end
  end
  return items
end

local function find_test(worktree, label)
  local n = label:match("^B%-(%d+)$")
  if not n then return nil end
  for _, pat in ipairs({ "**/test_b" .. n .. "_*.py", "**/*[bB]" .. n .. "[._-]*.test.*", "**/*[bB]" .. n .. "*.spec.*" }) do
    local hits = vim.fn.globpath(worktree, pat, false, true)
    hits = vim.tbl_filter(function(p) return not p:find("/node_modules/") end, hits)
    if #hits > 0 then return hits[1] end
  end
end

local function render(buf, ctx)
  local width = vim.api.nvim_win_get_width(ctx.win) - 2
  local checked = 0
  for _, it in ipairs(ctx.items) do if ctx.state[it.key] then checked = checked + 1 end end
  local lines, hls, row_item = {}, {}, {}
  local function add(text, hl_list, item)
    table.insert(lines, text)
    for _, h in ipairs(hl_list or {}) do table.insert(hls, { #lines - 1, h[1], h[2], h[3] }) end
    if item then row_item[#lines] = item end
  end
  local head = " SPEC"
  local count = checked .. "/" .. #ctx.items .. " checked"
  add(head .. string.rep(" ", math.max(width - #head - #count, 1)) .. count, { { 0, #head, "ReviewTaskTitle" }, { #head, -1, checked == #ctx.items and "ReviewGroupDone" or "ReviewGroupCount" } })
  add(" x tick · ⏎ open test · K full text", { { 0, -1, "ReviewHint" } })
  add("")
  for _, it in ipairs(ctx.items) do
    local on = ctx.state[it.key]
    local box = on and "☑ " or "☐ "
    local label = it.label .. "  "
    local title = it.title
    local room = width - 2 - vim.fn.strdisplaywidth(box) - vim.fn.strdisplaywidth(label)
    if vim.fn.strdisplaywidth(title) > room then title = vim.fn.strcharpart(title, 0, room - 1) .. "…" end
    local line = " " .. box .. label .. title
    add(line, {
      { 1, 1 + #box, on and "ReviewReadMark" or "ReviewHint" },
      { 1 + #box, 1 + #box + #label, on and "ReviewReadName" or "ReviewBaseRef" },
      { 1 + #box + #label, -1, on and "ReviewReadName" or "Normal" },
    }, it)
    if it.detail ~= "" and not on then
      local d = it.detail
      for _ = 1, 2 do
        if d == "" then break end
        local piece = vim.fn.strcharpart(d, 0, width - 6)
        d = vim.fn.strcharpart(d, width - 6)
        if d ~= "" and _ == 2 then piece = vim.fn.strcharpart(piece, 0, width - 7) .. "…" end
        add("     " .. piece, { { 0, -1, "ReviewDir" } }, it)
      end
    end
  end
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(buf, NS, 0, -1)
  for _, h in ipairs(hls) do
    pcall(vim.api.nvim_buf_set_extmark, buf, NS, h[1], h[2], { end_col = h[3] == -1 and #lines[h[1] + 1] or h[3], hl_group = h[4] })
  end
  ctx.row_item = row_item
end

function M.toggle()
  local v = require("diffview.lib").get_current_view()
  if not (v and v.lane and v.lane.path) then
    return vim.notify("Open a review of a Lane task first (<leader>gR)", vim.log.levels.WARN)
  end
  -- Close it if it is open in this tab.
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.bo[vim.api.nvim_win_get_buf(w)].filetype == "reviewspec" then return vim.api.nvim_win_close(w, true) end
  end
  local r = v.lane
  local items = M.items(r.path)
  if #items == 0 then return vim.notify("No behavior spec or checklist found for this task.") end

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].filetype = "reviewspec"
  vim.bo[buf].bufhidden = "wipe"
  vim.cmd("botright vsplit")
  local win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(win, buf)
  vim.api.nvim_win_set_width(win, 50)
  local wo = vim.wo[win]
  wo.number, wo.relativenumber, wo.signcolumn, wo.statuscolumn, wo.foldcolumn = false, false, "no", "", "0"
  wo.wrap, wo.cursorline, wo.winfixwidth, wo.spell = false, true, true, false
  wo.winhighlight = "Normal:DiffviewNormal,EndOfBuffer:DiffviewEndOfBuffer,CursorLine:DiffviewCursorLine"
  wo.winbar = ""

  local ctx = { win = win, items = items, state = load(r.branch, r.path) }
  render(buf, ctx)
  vim.api.nvim_win_set_cursor(win, { math.min(4, vim.api.nvim_buf_line_count(buf)), 0 })

  local function item() return ctx.row_item[vim.api.nvim_win_get_cursor(0)[1]] end
  local o = function(desc) return { buffer = buf, desc = desc, nowait = true } end
  vim.keymap.set("n", "x", function()
    local it = item()
    if not it then return end
    ctx.state[it.key] = not ctx.state[it.key] or nil
    save(r.branch, r.path, ctx.state)
    render(buf, ctx)
  end, o("Tick / untick"))
  vim.keymap.set("n", "<CR>", function()
    local it = item()
    if not it then return end
    local test = find_test(r.path, it.label)
    if not test then return vim.notify("No test file found for " .. it.label) end
    vim.cmd("wincmd h")
    vim.cmd("tabnew " .. vim.fn.fnameescape(test))
  end, o("Open the test"))
  vim.keymap.set("n", "K", function()
    local it = item()
    if not it then return end
    local lines = {}
    for _, l in ipairs(it.full) do vim.list_extend(lines, vim.split(l, "\n")) end
    local fbuf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(fbuf, 0, -1, false, lines)
    vim.bo[fbuf].filetype = "markdown"
    vim.bo[fbuf].bufhidden = "wipe"
    local w = math.min(90, vim.o.columns - 10)
    local fw = vim.api.nvim_open_win(fbuf, true, {
      relative = "editor", width = w, height = math.min(#lines + 4, 20), row = 3, col = math.floor((vim.o.columns - w) / 2),
      style = "minimal", title = " " .. it.label .. " ", title_pos = "center",
    })
    vim.wo[fw].wrap, vim.wo[fw].linebreak = true, true
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = fbuf })
    vim.keymap.set("n", "<Esc>", "<cmd>close<cr>", { buffer = fbuf })
  end, o("Full text"))
  vim.keymap.set("n", "q", function() vim.api.nvim_win_close(win, true) end, o("Close"))
end

return M
