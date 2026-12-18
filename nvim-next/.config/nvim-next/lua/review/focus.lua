-- Focus mode for a branch review (<leader>rv). One pane, no file list.
-- The real file (NEW) opens in its own tab. Gitsigns compares it with the
-- review base, so changed lines are green and deleted lines show in red
-- between the code, like a GitHub PR.
--
-- Keys in focus mode:
--   ]f / [f      next / previous file (]f skips files you have read)
--   <leader>rx   mark this file as read, go to the next unread file
--   ]c / [c      next / previous change
--   q            back to the two-pane review, on the same file
--
-- Focus mode needs a review of a Lane worktree, because it opens the real files.
local lane = require("review.lane")

local M = {}

-- { view, tab, files, index, bufs = { [bufnr] = true } } while focus mode is on.
local S

local function gs() return require("gitsigns") end

local function read_state()
  return lane.read_state(S.view.lane.branch, S.view.lane.path)
end

local function is_read(state, f) return lane.is_read(state, S.view.lane.path, f.path) end

function _G.ReviewFocusBar()
  if not S then return "" end
  local f = S.files[S.index]
  if not f then return "" end
  local state = read_state()
  local nread = 0
  for _, x in ipairs(S.files) do if is_read(state, x) then nread = nread + 1 end end
  local dir = vim.fn.fnamemodify(f.path, ":h")
  local mark = is_read(state, f) and "%#ReviewReadMark# ✓%*" or ""
  return table.concat({
    "%#ReviewNewPill# FOCUS%*  %#ReviewWinbarRef#", f.basename:gsub("%%", "%%%%"), "%*", mark,
    "  %#ReviewWinbar#", dir ~= "." and dir:gsub("%%", "%%%%") or "", "%*",
    "%=%#ReviewWinbar#file ", S.index, "/", #S.files, " · ", nread, " read · ]f next · <leader>rx read · q back %*",
  })
end

local KEYS = { "]f", "[f", "<leader>rx", "]c", "[c", "q" }

-- The NEW side of the review uses the same buffer, with Diffview's own keys
-- (q, <leader>rx, ...). Save them before focus mode maps its keys, and put them back after.
local saved_maps = {}

local function unmap(buf)
  for _, k in ipairs(KEYS) do pcall(vim.keymap.del, "n", k, { buffer = buf }) end
  for _, m in ipairs(saved_maps[buf] or {}) do
    vim.api.nvim_buf_call(buf, function() vim.fn.mapset("n", false, m) end)
  end
  saved_maps[buf] = nil
end

local function map(buf)
  if not saved_maps[buf] then
    saved_maps[buf] = {}
    vim.api.nvim_buf_call(buf, function()
      for _, k in ipairs(KEYS) do
        local m = vim.fn.maparg(k, "n", false, true) -- maparg expands <leader> itself
        if m.buffer == 1 then table.insert(saved_maps[buf], m) end
      end
    end)
  end
  local o = function(desc) return { buffer = buf, desc = desc, nowait = true } end
  vim.keymap.set("n", "]f", function() M.step(1, true) end, o("Focus: next unread file"))
  vim.keymap.set("n", "[f", function() M.step(-1, false) end, o("Focus: previous file"))
  vim.keymap.set("n", "<leader>rx", function() M.read_next() end, o("Focus: mark read, next unread file"))
  vim.keymap.set("n", "]c", function() gs().nav_hunk("next", { navigation_message = false }) end, o("Next change"))
  vim.keymap.set("n", "[c", function() gs().nav_hunk("prev", { navigation_message = false }) end, o("Previous change"))
  vim.keymap.set("n", "q", function() M.close() end, o("Back to the review"))
end

-- Show file number i in the focus window.
local function show(i)
  S.index = i
  local f = S.files[i]
  local path = S.view.lane.path .. "/" .. f.path
  if vim.fn.filereadable(path) == 0 then
    vim.notify(f.path .. " was deleted on this branch. Use the two-pane review for it.", vim.log.levels.WARN)
  end
  vim.cmd("edit " .. vim.fn.fnameescape(path))
  local buf = vim.api.nvim_get_current_buf()
  S.bufs[buf] = true
  map(buf)
  vim.wo.winbar = "%{%v:lua.ReviewFocusBar()%}"
  vim.wo.wrap = false
  -- Compare with the review base (this buffer only), then go to the first change.
  -- The hunks arrive a moment after the base changes, so try a few times.
  gs().change_base(S.view.lane.base, false, function()
    local tries = 0
    local function jump()
      if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_get_current_buf() ~= buf then return end
      local hunks = gs().get_hunks(buf) or {}
      if #hunks > 0 then
        local line = math.max(hunks[1].added.start, 1)
        pcall(vim.api.nvim_win_set_cursor, 0, { math.min(line, vim.api.nvim_buf_line_count(buf)), 0 })
        vim.cmd("normal! zz")
      elseif tries < 10 then
        tries = tries + 1
        vim.defer_fn(jump, 100)
      end
    end
    vim.schedule(jump)
  end)
end

function M.step(delta, skip_read)
  if not S then return end
  local state = read_state()
  local i = S.index
  for _ = 1, #S.files do
    i = i + delta
    if i < 1 or i > #S.files then break end
    if not (skip_read and is_read(state, S.files[i])) then return show(i) end
  end
  vim.notify(delta > 0 and "No more unread files. q goes back to the review." or "This is the first file.")
end

function M.read_next()
  if not S then return end
  local f = S.files[S.index]
  lane.set_read(S.view.lane.branch, S.view.lane.path, f.path, true, S.view.lane.path)
  M.step(1, true)
end

function M.open()
  local v = require("diffview.lib").get_current_view()
  if not (v and v.lane) then return vim.notify("Open a branch review first (<leader>R)", vim.log.levels.WARN) end
  if not (v.lane.path and vim.fn.isdirectory(v.lane.path) == 1) then
    return vim.notify("Focus mode needs a Lane worktree (it opens the real files).", vim.log.levels.WARN)
  end
  local files = v.panel:ordered_file_list()
  if #files == 0 then return vim.notify("No files in this review.") end
  local cur = v.panel.cur_file
  local index = 1
  for i, f in ipairs(files) do if cur and f.path == cur.path then index = i end end

  S = { view = v, review_tab = vim.api.nvim_get_current_tabpage(), files = files, bufs = {}, saved = {} }
  vim.cmd("tabnew")
  S.tab = vim.api.nvim_get_current_tabpage()
  vim.t[S.tab].review_focus = true -- lua/next/winbar.lua skips this tab
  local scratch = vim.api.nvim_get_current_buf()
  -- Deleted lines in place, line colors, and word colors (gitsigns options are global,
  -- so they go back to their old values in M.close).
  local cfg = require("gitsigns.config").config
  S.saved = { show_deleted = cfg.show_deleted, linehl = cfg.linehl, word_diff = cfg.word_diff }
  gs().toggle_deleted(true)
  gs().toggle_linehl(true)
  gs().toggle_word_diff(true)
  vim.o.showtabline = 0
  show(index)
  if vim.api.nvim_buf_is_valid(scratch) and scratch ~= vim.api.nvim_get_current_buf() then
    pcall(vim.api.nvim_buf_delete, scratch, { force = true })
  end
end

function M.close()
  if not S then return end
  local s = S
  S = nil
  gs().toggle_deleted(s.saved.show_deleted)
  gs().toggle_linehl(s.saved.linehl)
  gs().toggle_word_diff(s.saved.word_diff)
  for buf in pairs(s.bufs) do
    if vim.api.nvim_buf_is_valid(buf) then
      unmap(buf)
      vim.api.nvim_buf_call(buf, function() pcall(gs().reset_base, false) end)
    end
  end
  local file = s.files[s.index]
  if vim.api.nvim_tabpage_is_valid(s.tab) then
    vim.api.nvim_set_current_tabpage(s.tab)
    vim.cmd("tabclose")
  end
  if vim.api.nvim_tabpage_is_valid(s.review_tab) then
    vim.api.nvim_set_current_tabpage(s.review_tab)
    -- Back on the same file in the two-pane review.
    if file and s.view.set_file then pcall(s.view.set_file, s.view, file, false) end
    s.view.panel:render()
    s.view.panel:redraw()
  end
end

return M
