-- Notes list: all review notes of the branch in a split at the bottom of the
-- review (like the PROBLEMS panel of an IDE). Open with <leader>ro.
--
--   ✎ app/routers/interviews.py:42   Check the status code here
--   ✓ app/schemas/interviews.py:10   Rename this field          (done)
--
-- <CR> goes to the note in the diff, x marks it done / open, e opens the raw
-- notes file, r reloads, q closes.
local lane = require("review.lane")

local M = {}
local NS = vim.api.nvim_create_namespace("review_notes_list")
local S = { buf = nil, win = nil }

local function view() return require("diffview.lib").get_current_view() end
local function rcwd(r) return r and (r.path or r.repo) or nil end

-- The n-th note line in the notes file ("- [ ] `path:line`: text").
local function note_line_index(lines, n)
  local seen = 0
  for i, l in ipairs(lines) do
    if l:match("^%- %[[ xX]%] `[^`]+`") then
      seen = seen + 1
      if seen == n then return i end
    end
  end
end

local function draw()
  local v = view()
  if not (v and v.lane and S.buf and vim.api.nvim_buf_is_valid(S.buf)) then return end
  local notes, open = lane.notes(v.lane.branch, rcwd(v.lane))
  S.notes = notes
  local lines, marks = {}, {}
  local head = (" Review notes · %d open · %d done"):format(open, #notes - open)
  local keys = "⏎ go   x done   e edit file   r reload   q close "
  local width = S.win and vim.api.nvim_win_is_valid(S.win) and vim.api.nvim_win_get_width(S.win) or 100
  table.insert(lines, head .. string.rep(" ", math.max(width - vim.fn.strdisplaywidth(head) - vim.fn.strdisplaywidth(keys), 2)) .. keys)
  table.insert(marks, { 0, 0, #head, "ReviewGroup" })
  table.insert(marks, { 0, #lines[1] - #keys, #lines[1], "ReviewHint" })
  if #notes == 0 then
    table.insert(lines, "   No notes yet. Add one with <leader>rc on a line of the diff.")
    table.insert(marks, { 1, 0, #lines[2], "ReviewHint" })
  end
  for _, n in ipairs(notes) do
    local icon = n.done and " ✓ " or " ✎ "
    local loc = n.path .. (n.line and (":" .. n.line) or "") .. (n.old and " (old)" or "")
    local pad = string.rep(" ", math.max(42 - vim.fn.strdisplaywidth(loc), 2))
    local text = " " .. icon .. loc .. pad .. n.text
    table.insert(lines, text)
    local row = #lines - 1
    table.insert(marks, { row, 1, 1 + #icon, n.done and "ReviewNoteDoneIcon" or "ReviewNoteIcon" })
    table.insert(marks, { row, 1 + #icon, 1 + #icon + #loc, n.done and "ReviewReadName" or "DiffviewFilePanelPath" })
    table.insert(marks, { row, #text - #n.text, #text, n.done and "ReviewReadName" or "Normal" })
  end
  vim.bo[S.buf].modifiable = true
  vim.api.nvim_buf_set_lines(S.buf, 0, -1, false, lines)
  vim.bo[S.buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(S.buf, NS, 0, -1)
  for _, m in ipairs(marks) do
    pcall(vim.api.nvim_buf_set_extmark, S.buf, NS, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end
end

local function note_at_cursor()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  return S.notes and S.notes[row - 1], row - 1
end

-- Go to the note: select its file in the review, then its line on the right side.
local function go()
  local n = note_at_cursor()
  local v = view()
  if not (n and v) then return end
  v:set_file_by_path(n.path, true, true)
  local tries = 0
  local function jump()
    tries = tries + 1
    local layout = v.cur_layout
    local cur = v.panel.cur_file
    local side = layout and (n.old and layout.a or layout.b)
    if cur and cur.path == n.path and side and side.id and vim.api.nvim_win_is_valid(side.id) then
      vim.api.nvim_set_current_win(side.id)
      if n.line then
        local last = vim.api.nvim_buf_line_count(vim.api.nvim_win_get_buf(side.id))
        pcall(vim.api.nvim_win_set_cursor, side.id, { math.min(n.line, last), 0 })
        vim.cmd("normal! zz")
      end
    elseif tries < 15 then
      vim.defer_fn(jump, 60)
    end
  end
  vim.defer_fn(jump, 60)
end

-- x: "- [ ]" <-> "- [x]" in the notes file.
local function toggle_done()
  local _, idx = note_at_cursor()
  local v = view()
  if not (v and idx and idx >= 1) then return end
  local path = lane.notes_path(v.lane.branch, rcwd(v.lane))
  if not path or vim.fn.filereadable(path) == 0 then return end
  local lines = vim.fn.readfile(path)
  local i = note_line_index(lines, idx)
  if not i then return end
  if lines[i]:match("^%- %[ %]") then
    lines[i] = lines[i]:gsub("^%- %[ %]", "- [x]", 1)
  else
    lines[i] = lines[i]:gsub("^%- %[[xX]%]", "- [ ]", 1)
  end
  vim.fn.writefile(lines, path)
  draw()
  -- Update the ✎ marks in the diff and the counts in the file list.
  if v.panel then v.panel:render(); v.panel:redraw() end
  for _, side in ipairs({ "a", "b" }) do
    local w = v.cur_layout and v.cur_layout[side]
    if w and w.file and w.file.bufnr and vim.api.nvim_buf_is_valid(w.file.bufnr) then
      require("review.core").show_notes(w.file.bufnr, side, w.file.path)
    end
  end
end

function M.close()
  if S.win and vim.api.nvim_win_is_valid(S.win) then pcall(vim.api.nvim_win_close, S.win, true) end
  S.win = nil
end

function M.toggle()
  if S.win and vim.api.nvim_win_is_valid(S.win) then return M.close() end
  M.open()
end

function M.open()
  local v = view()
  if not (v and v.lane) then
    return vim.notify("Open a branch review first (<leader>gR)", vim.log.levels.WARN)
  end
  if not (S.buf and vim.api.nvim_buf_is_valid(S.buf)) then
    S.buf = vim.api.nvim_create_buf(false, true)
    vim.bo[S.buf].filetype = "reviewnotes"
    vim.bo[S.buf].bufhidden = "hide"
    local function map(lhs, fn, desc) vim.keymap.set("n", lhs, fn, { buffer = S.buf, nowait = true, desc = desc }) end
    map("<cr>", go, "Go to the note")
    map("x", toggle_done, "Mark note done / open")
    map("e", function()
      local vv = view()
      local p = vv and lane.notes_path(vv.lane.branch, rcwd(vv.lane))
      if p then M.close(); vim.cmd("tabnew " .. vim.fn.fnameescape(p)) end
    end, "Edit the notes file")
    map("r", draw, "Reload")
    map("q", M.close, "Close")
  end
  local back = vim.api.nvim_get_current_win()
  vim.cmd("botright split")
  S.win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(S.win, S.buf)
  local _, open = lane.notes(v.lane.branch, rcwd(v.lane))
  local n = #(lane.notes(v.lane.branch, rcwd(v.lane)))
  vim.api.nvim_win_set_height(S.win, math.max(4, math.min(n + 2, 12)))
  local wo = vim.wo[S.win]
  wo.number, wo.relativenumber, wo.signcolumn, wo.statuscolumn, wo.foldcolumn = false, false, "no", "", "0"
  wo.wrap, wo.list, wo.cursorline, wo.winfixheight, wo.spell = false, false, true, true, false
  draw()
  -- Cursor on the first open note.
  for i, note in ipairs(S.notes or {}) do
    if not note.done then pcall(vim.api.nvim_win_set_cursor, S.win, { i + 1, 0 }); break end
  end
  if open == 0 and vim.api.nvim_win_is_valid(back) and n == 0 then vim.api.nvim_set_current_win(back) end
end

return M
