-- Preview tabs and a tab limit, like VS Code.
--
-- Preview tab: a file you only look at (picker, gd, explorer) opens in italic
-- at the right end of the tab bar. The next file you only look at replaces it.
-- The tab becomes a normal tab when you edit it, save it, or press <leader>bk.
--
-- Tab limit: if more than M.max_tabs files are open, the oldest tab closes.
-- Only tabs that are saved, not pinned, and not on screen can close.
--
-- Neither rule runs in a review (Diffview), in focus mode, in diff windows,
-- or while a session loads.
local M = {}

M.max_tabs = 8

local api = vim.api

local function is_file_buf(buf)
  if not api.nvim_buf_is_valid(buf) then return false end
  local bo = vim.bo[buf]
  if bo.buftype ~= "" or not bo.buflisted then return false end
  local name = api.nvim_buf_get_name(buf)
  return name ~= "" and not name:match("^%a[%w+.-]*://")
end

local function on_screen(buf) return #vim.fn.win_findbuf(buf) > 0 end

local function pinned(buf)
  local ok, groups = pcall(require, "bufferline.groups")
  return ok and groups._is_pinned({ id = buf }) or false
end

-- True when the current window is in a review, focus mode, or a diff.
local function special_view()
  if vim.wo.diff or vim.t.review_focus or vim.g.SessionLoad then return true end
  local ok, lib = pcall(require, "diffview.lib")
  return ok and lib.get_current_view() ~= nil
end

local function close(buf)
  if vim.bo[buf].modified or on_screen(buf) or pinned(buf) then return false end
  -- :bdelete keeps the jump list, so <C-o> can still go back to the file.
  return pcall(vim.cmd, "bdelete " .. buf)
end

function M.is_preview(buf) return vim.b[buf or 0].preview_tab == true end

function M.keep(buf)
  buf = (buf == nil or buf == 0) and api.nvim_get_current_buf() or buf
  if M.is_preview(buf) then
    vim.b[buf].preview_tab = false
    vim.cmd.redrawtabline()
  end
end

local function enforce_limit()
  local bufs = {}
  for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
    if is_file_buf(info.bufnr) then table.insert(bufs, info) end
  end
  if #bufs <= M.max_tabs then return end
  table.sort(bufs, function(a, b) return a.lastused < b.lastused end)
  local extra = #bufs - M.max_tabs
  for _, info in ipairs(bufs) do
    if extra <= 0 then break end
    if close(info.bufnr) then extra = extra - 1 end
  end
end

-- "No file open": a small page for an editor window next to the explorer
-- (the start screen needs the full width). Keys work like on the start screen.
local EMPTY_KEYS = {
  { "f", "Find file", "<leader>ff" },
  { "r", "Recent files", "<leader>fr" },
  { "g", "Find text", "<leader>sg" },
  { "L", "Lane Inbox", "<leader>L" },
  { "v", "Review a Lane task", "<leader>gR" },
  { "s", "Start screen", nil },
}
local empty_ns = api.nvim_create_namespace("ui_empty_page")

local function draw_empty(buf, win)
  if not (api.nvim_buf_is_valid(buf) and api.nvim_win_is_valid(win)) then return end
  local w, h = api.nvim_win_get_width(win), api.nvim_win_get_height(win)
  local body = { { "No file open", "SnacksDashboardTitle" }, { "", nil } }
  for _, k in ipairs(EMPTY_KEYS) do table.insert(body, { k, "key" }) end
  local inner = 30
  local left = math.max(0, math.floor((w - inner) / 2))
  local top = math.max(0, math.floor((h - #body) / 2) - 1)
  local lines = {}
  for _ = 1, top do table.insert(lines, "") end
  for _, item in ipairs(body) do
    if item[2] == "key" then
      local k = item[1]
      table.insert(lines, string.rep(" ", left) .. k[2] .. string.rep(" ", inner - #k[2] - #k[1]) .. k[1])
    else
      local text = item[1]
      table.insert(lines, string.rep(" ", math.max(0, math.floor((w - vim.fn.strdisplaywidth(text)) / 2))) .. text)
    end
  end
  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  api.nvim_buf_clear_namespace(buf, empty_ns, 0, -1)
  for i, item in ipairs(body) do
    local row = top + i - 1
    if item[2] == "key" then
      local k = item[1]
      local line = lines[row + 1]
      api.nvim_buf_set_extmark(buf, empty_ns, row, left, { end_col = left + #k[2], hl_group = "SnacksDashboardDesc" })
      api.nvim_buf_set_extmark(buf, empty_ns, row, #line - #k[1], { end_col = #line, hl_group = "SnacksDashboardKey" })
    elseif item[2] then
      api.nvim_buf_set_extmark(buf, empty_ns, row, 0, { end_col = #lines[row + 1], hl_group = item[2] })
    end
  end
end

function M.empty_page(win)
  win = win or api.nvim_get_current_win()
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "ui_empty"
  api.nvim_win_set_buf(win, buf)
  local wo = vim.wo[win]
  wo.number, wo.relativenumber, wo.signcolumn, wo.statuscolumn, wo.foldcolumn = false, false, "no", "", "0"
  wo.cursorline, wo.list, wo.wrap, wo.spell = false, false, false, false
  wo.fillchars = "eob: "
  draw_empty(buf, win)
  for _, k in ipairs(EMPTY_KEYS) do
    vim.keymap.set("n", k[1], function()
      if k[3] then api.nvim_feedkeys(vim.keycode(k[3]), "m", false) else Snacks.dashboard() end
    end, { buffer = buf, nowait = true, desc = k[2] })
  end
  api.nvim_create_autocmd({ "WinResized", "VimResized" }, {
    buffer = nil,
    group = api.nvim_create_augroup("ui_empty_page_" .. buf, { clear = true }),
    callback = function(ev)
      if not api.nvim_buf_is_valid(buf) then return true end
      for _, w in ipairs(vim.fn.win_findbuf(buf)) do draw_empty(buf, w) end
    end,
  })
end

function M.setup()
  local group = api.nvim_create_augroup("ui_tabs", { clear = true })

  -- A file read from disk is "fresh". Files loaded in the background
  -- (LSP rename, grep tools) never get a window, so they never become previews.
  api.nvim_create_autocmd("BufReadPost", {
    group = group,
    callback = function(ev)
      if vim.v.vim_did_enter == 1 and not vim.g.SessionLoad then vim.b[ev.buf].fresh_tab = true end
    end,
  })

  api.nvim_create_autocmd("BufWinEnter", {
    group = group,
    callback = function(ev)
      local buf = ev.buf
      if not is_file_buf(buf) or special_view() then
        vim.b[buf].fresh_tab = nil
        return
      end
      if vim.b[buf].fresh_tab then
        vim.b[buf].fresh_tab = nil
        -- The old preview closes (if it is saved and off screen); this file takes its place.
        for _, other in ipairs(api.nvim_list_bufs()) do
          if other ~= buf and M.is_preview(other) then close(other) end
        end
        vim.b[buf].preview_tab = true
      end
      enforce_limit()
    end,
  })

  api.nvim_create_autocmd({ "InsertEnter", "BufWritePost" }, {
    group = group,
    callback = function(ev) M.keep(ev.buf) end,
  })
  api.nvim_create_autocmd("TextChanged", {
    group = group,
    callback = function(ev)
      if vim.bo[ev.buf].modified then M.keep(ev.buf) end
    end,
  })

  -- When you close the last file: the start screen if the window is full width,
  -- else (explorer or another side panel open) a small "No file open" page.
  -- Never an empty [No Name] buffer.
  api.nvim_create_autocmd("BufDelete", {
    group = group,
    callback = function()
      vim.schedule(function()
        if vim.g.SessionLoad or vim.v.exiting ~= vim.NIL or special_view() then return end
        local ft = vim.bo.filetype
        if ft == "snacks_dashboard" or ft == "ui_empty" then return end -- already there (no loop)
        local listed = vim.tbl_filter(function(b)
          return api.nvim_buf_is_valid(b) and vim.bo[b].buflisted
        end, api.nvim_list_bufs())
        if #listed > 1 then return end
        local b = listed[1]
        if b and not (api.nvim_buf_get_name(b) == "" and vim.bo[b].buftype == "" and not vim.bo[b].modified
          and api.nvim_buf_line_count(b) == 1 and api.nvim_buf_get_lines(b, 0, 1, false)[1] == "") then
          return
        end
        -- The editor window: the one that shows the empty buffer, else the current normal window.
        local win = api.nvim_get_current_win()
        for _, w in ipairs(api.nvim_tabpage_list_wins(0)) do
          if b and api.nvim_win_get_buf(w) == b then win = w break end
        end
        if vim.bo[api.nvim_win_get_buf(win)].buftype ~= "" and not (b and api.nvim_win_get_buf(win) == b) then return end
        api.nvim_set_current_win(win)
        -- The empty buffer goes away as soon as a page replaces it.
        if b and api.nvim_buf_is_valid(b) then
          vim.bo[b].buflisted = false
          vim.bo[b].bufhidden = "wipe"
        end
        if api.nvim_win_get_width(win) >= vim.o.columns - 2 and Snacks and Snacks.dashboard then
          Snacks.dashboard()
        else
          M.empty_page(win)
        end
      end)
    end,
  })

  -- `:q` on the last editor window leaves only the explorer, and the explorer then
  -- fills the screen. So give the editor area back: close the file, then show the
  -- most recent other file, or the "No file open" page.
  api.nvim_create_autocmd("WinClosed", {
    group = group,
    callback = function(ev)
      local closed_buf = ev.buf
      -- The explorer still has its normal width here (the window is not closed yet).
      local widths = {}
      for _, w in ipairs(api.nvim_tabpage_list_wins(0)) do widths[w] = api.nvim_win_get_width(w) end
      vim.schedule(function()
        if vim.g.SessionLoad or vim.v.exiting ~= vim.NIL or special_view() then return end
        local sidebar
        for _, w in ipairs(api.nvim_tabpage_list_wins(0)) do
          if api.nvim_win_get_config(w).relative == "" then
            local b = api.nvim_win_get_buf(w)
            local ft = vim.bo[b].filetype
            if vim.bo[b].buftype == "" or ft == "ui_empty" or ft == "snacks_dashboard" then return end
            if ft == "snacks_layout_box" or ft == "snacks_picker_list" then sidebar = w end
          end
        end
        if not sidebar then return end
        vim.cmd("botright vnew")
        local win = api.nvim_get_current_win()
        if widths[sidebar] and widths[sidebar] < vim.o.columns / 2 then
          api.nvim_win_set_width(sidebar, widths[sidebar])
        end
        local scratch = api.nvim_get_current_buf()
        vim.bo[scratch].bufhidden = "wipe"
        vim.bo[scratch].buflisted = false
        if api.nvim_buf_is_valid(closed_buf) and vim.bo[closed_buf].buflisted then
          close(closed_buf)
        end
        local recent
        for _, info in ipairs(vim.fn.getbufinfo({ buflisted = 1 })) do
          if is_file_buf(info.bufnr) and (not recent or info.lastused > recent.lastused) then recent = info end
        end
        if recent then
          api.nvim_win_set_buf(win, recent.bufnr)
        else
          M.empty_page(win)
        end
      end)
    end,
  })

  vim.keymap.set("n", "<leader>bk", function() M.keep() end, { desc = "Keep tab (not a preview)" })
end

return M
