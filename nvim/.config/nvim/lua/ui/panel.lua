-- Bottom panel with tabs, like VS Code: TERMINAL · PROBLEMS · TESTS · OUTPUT.
--
-- One window at the bottom; each tab swaps its buffer into that window.
--   <leader>j        show / hide the panel (last tab)
--   <C-/>, <C-`>     show / hide the panel on TERMINAL (also in the terminal)
--   <Tab> <S-Tab>    next / previous tab (normal mode, in the panel)
--   q                hide the panel (normal mode, in the panel)
-- Click a tab name in the bar to switch to it.
local M = {}
local api = vim.api

M.tabs = {
  { key = "terminal", label = "TERMINAL" },
  { key = "problems", label = "PROBLEMS" },
  { key = "tests", label = "TESTS" },
  { key = "output", label = "OUTPUT" },
}
local S = { win = nil, tab = "terminal", bufs = {}, height = 14 }
local NS = api.nvim_create_namespace("ui_panel")

local function valid_win() return S.win and api.nvim_win_is_valid(S.win) and api.nvim_win_get_tabpage(S.win) == api.nvim_get_current_tabpage() end
local function valid_buf(b) return b and api.nvim_buf_is_valid(b) end

local function root()
  local ok, lv = pcall(function() return LazyVim.root() end)
  return ok and lv or vim.fn.getcwd()
end

-- The window that had focus before the panel, for jumps from PROBLEMS.
local function editor_win()
  for _, w in ipairs(api.nvim_tabpage_list_wins(0)) do
    if w ~= S.win and api.nvim_win_get_config(w).relative == "" and vim.bo[api.nvim_win_get_buf(w)].buftype == "" then
      return w
    end
  end
end

local function scratch(name)
  local b = api.nvim_create_buf(false, true)
  vim.bo[b].bufhidden = "hide"
  vim.bo[b].filetype = "uipanel"
  pcall(api.nvim_buf_set_name, b, "panel://" .. name)
  return b
end

local function set_lines(b, lines, marks)
  vim.bo[b].modifiable = true
  api.nvim_buf_set_lines(b, 0, -1, false, lines)
  vim.bo[b].modifiable = false
  api.nvim_buf_clear_namespace(b, NS, 0, -1)
  for _, m in ipairs(marks or {}) do
    pcall(api.nvim_buf_set_extmark, b, NS, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end
end

-- ---------------------------------------------------------------------------
-- Tabs
-- ---------------------------------------------------------------------------

local function job_alive(b)
  local ok, chan = pcall(function() return vim.bo[b].channel end)
  return ok and chan and chan > 0 and vim.fn.jobwait({ chan }, 0)[1] == -1
end

local function term_buf()
  local b = S.bufs.terminal
  if valid_buf(b) and job_alive(b) then return b end
  if valid_buf(b) then pcall(api.nvim_buf_delete, b, { force = true }) end
  b = api.nvim_create_buf(false, false)
  vim.bo[b].bufhidden = "hide"
  api.nvim_buf_call(b, function() vim.fn.jobstart(vim.o.shell, { term = true, cwd = root() }) end)
  vim.bo[b].buflisted = false
  S.bufs.terminal = b
  return b
end

-- PROBLEMS: all diagnostics of loaded files, errors first, grouped by file.
local SEV = {
  [1] = { "✖", "DiagnosticError" }, [2] = { "⚠", "DiagnosticWarn" },
  [3] = { "ⓘ", "DiagnosticInfo" }, [4] = { "·", "DiagnosticHint" },
}
local function problems_buf()
  local b = S.bufs.problems
  if not valid_buf(b) then b = scratch("problems"); S.bufs.problems = b end
  local by_file, files = {}, {}
  for _, d in ipairs(vim.diagnostic.get(nil)) do
    if valid_buf(d.bufnr) then
      local name = api.nvim_buf_get_name(d.bufnr)
      if not by_file[name] then by_file[name] = {}; table.insert(files, name) end
      table.insert(by_file[name], d)
    end
  end
  table.sort(files)
  local lines, marks, targets = {}, {}, {}
  local cwd = vim.fn.getcwd() .. "/"
  for _, f in ipairs(files) do
    local list = by_file[f]
    table.sort(list, function(a, c) return a.severity < c.severity or (a.severity == c.severity and a.lnum < c.lnum) end)
    local rel = f:sub(1, #cwd) == cwd and f:sub(#cwd + 1) or vim.fn.fnamemodify(f, ":~")
    local head = "  " .. vim.fn.fnamemodify(rel, ":t") .. "  " .. vim.fn.fnamemodify(rel, ":h") .. "  " .. #list
    table.insert(lines, head)
    local n = #vim.fn.fnamemodify(rel, ":t") + 2
    table.insert(marks, { #lines - 1, 2, n, "Directory" })
    table.insert(marks, { #lines - 1, n, #head, "Comment" })
    targets[#lines] = { bufnr = list[1].bufnr, lnum = list[1].lnum, col = list[1].col }
    for _, d in ipairs(list) do
      local s = SEV[d.severity] or SEV[4]
      local msg = d.message:gsub("\n.*", "")
      local pos = (d.lnum + 1) .. ":" .. (d.col + 1)
      local src = d.source and ("  " .. d.source) or ""
      local text = "    " .. s[1] .. " " .. msg .. "  " .. pos .. src
      table.insert(lines, text)
      table.insert(marks, { #lines - 1, 4, 4 + #s[1], s[2] })
      table.insert(marks, { #lines - 1, #text - #pos - #src, #text, "Comment" })
      targets[#lines] = { bufnr = d.bufnr, lnum = d.lnum, col = d.col }
    end
  end
  if #lines == 0 then
    lines = { "  No problems in the open files. ✓" }
    marks = { { 0, 0, #lines[1], "DiagnosticOk" } }
  end
  set_lines(b, lines, marks)
  S.targets = targets
  return b
end

local function test_cmd(dir)
  if vim.fn.executable(dir .. "/.venv/bin/python") == 1 then
    return ".venv/bin/python -m pytest -q -m 'not integration'"
  elseif vim.fn.filereadable(dir .. "/package.json") == 1 then
    return "npx vitest run"
  end
end

-- TESTS: the project's test command in a terminal. r runs it (again).
-- For one test or one file use neotest: <leader>tr, <leader>tt, <leader>ts.
local function tests_buf()
  local b = S.bufs.tests
  if valid_buf(b) then return b end
  b = scratch("tests")
  S.bufs.tests = b
  local cmd = test_cmd(root())
  local lines = {
    "",
    cmd and ("  r  run the tests:  " .. cmd) or "  No test command found here (.venv or package.json).",
    "",
    "  One test or one file (neotest):",
    "     <leader>tr  nearest test     <leader>tt  this file     <leader>ts  test tree     <leader>to  output",
  }
  set_lines(b, lines, { { 1, 0, #lines[2], "Title" }, { 3, 0, #lines[4], "Comment" }, { 4, 0, #lines[5], "Comment" } })
  return b
end

function M.run_tests()
  local dir = root()
  local cmd = test_cmd(dir)
  if not cmd then return vim.notify("No test command found here", vim.log.levels.WARN) end
  local old = S.bufs.tests
  local b = api.nvim_create_buf(false, false)
  vim.bo[b].bufhidden = "hide"
  S.bufs.tests = b
  M.show("tests")
  api.nvim_buf_call(b, function() vim.fn.jobstart(cmd, { term = true, cwd = dir }) end)
  vim.bo[b].buflisted = false
  if valid_buf(old) and old ~= b then pcall(api.nvim_buf_delete, old, { force = true }) end
  M.attach_keys(b)
  vim.keymap.set("n", "r", M.run_tests, { buffer = b, nowait = true, desc = "Run the tests again" })
end

-- OUTPUT: notification history (newest at the bottom), then :messages.
local function output_buf()
  local b = S.bufs.output
  if not valid_buf(b) then b = scratch("output"); S.bufs.output = b end
  local lines, marks = {}, {}
  local ok, hist = pcall(function() return Snacks.notifier.get_history() end)
  local LV = { [vim.log.levels.ERROR] = { "ERROR", "DiagnosticError" }, [vim.log.levels.WARN] = { "WARN ", "DiagnosticWarn" } }
  if ok and hist then
    for _, n in ipairs(hist) do
      local t = os.date("%H:%M:%S", math.floor(n.added or os.time()))
      local lv = LV[n.level] or (n.level == "error" and LV[vim.log.levels.ERROR]) or (n.level == "warn" and LV[vim.log.levels.WARN]) or { "info ", "Comment" }
      local msg = vim.split(tostring(n.msg or ""), "\n")
      local head = "  " .. t .. "  " .. lv[1] .. "  " .. ((n.title and n.title ~= "") and (n.title .. ": ") or "") .. (msg[1] or "")
      table.insert(lines, head)
      table.insert(marks, { #lines - 1, 2, 10, "Comment" })
      table.insert(marks, { #lines - 1, 12, 12 + #lv[1], lv[2] })
      for i = 2, #msg do table.insert(lines, "                     " .. msg[i]) end
    end
  end
  local msgs = api.nvim_exec2("messages", { output = true }).output
  if msgs ~= "" then
    table.insert(lines, "")
    table.insert(lines, "  :messages")
    table.insert(marks, { #lines - 1, 0, 11, "Title" })
    for _, l in ipairs(vim.split(msgs, "\n")) do table.insert(lines, "  " .. l) end
  end
  if #lines == 0 then lines = { "  No output yet." } end
  set_lines(b, lines, marks)
  return b
end

local BUILD = { terminal = term_buf, problems = problems_buf, tests = tests_buf, output = output_buf }

-- ---------------------------------------------------------------------------
-- Window, bar, keys
-- ---------------------------------------------------------------------------

function _G.UiPanelBar()
  local parts = {}
  for i, t in ipairs(M.tabs) do
    local label = t.label
    if t.key == "problems" then
      local e = #vim.diagnostic.get(nil, { severity = vim.diagnostic.severity.ERROR })
      local w = #vim.diagnostic.get(nil, { severity = vim.diagnostic.severity.WARN })
      if e + w > 0 then label = label .. " " .. (e + w) end
    end
    local hl = t.key == S.tab and "%#PanelTabActive#" or "%#PanelTab#"
    table.insert(parts, ("%%%d@v:lua.UiPanelClick@%s  %s  %%X"):format(i, hl, label))
  end
  return "%#PanelBar#" .. table.concat(parts, "%#PanelBar#") .. "%#PanelBar#%=%#PanelHint#Tab next · q hide  "
end

function _G.UiPanelClick(i) M.show(M.tabs[i].key) end

function M.attach_keys(b)
  local function map(lhs, fn, desc) vim.keymap.set("n", lhs, fn, { buffer = b, nowait = true, desc = desc }) end
  map("q", M.hide, "Hide the panel")
  map("<Tab>", function() M.cycle(1) end, "Next panel tab")
  map("<S-Tab>", function() M.cycle(-1) end, "Previous panel tab")
end

local function prepare(b, key)
  if vim.b[b].ui_panel then return end
  vim.b[b].ui_panel = key
  M.attach_keys(b)
  if key == "problems" then
    vim.keymap.set("n", "<cr>", function()
      local t = S.targets and S.targets[api.nvim_win_get_cursor(0)[1]]
      local w = editor_win()
      if not (t and w) then return end
      api.nvim_set_current_win(w)
      api.nvim_win_set_buf(w, t.bufnr)
      pcall(api.nvim_win_set_cursor, w, { t.lnum + 1, t.col })
      vim.cmd("normal! zz")
    end, { buffer = b, desc = "Go to the problem" })
  elseif key == "tests" then
    vim.keymap.set("n", "r", M.run_tests, { buffer = b, nowait = true, desc = "Run the tests" })
  elseif key == "output" then
    vim.keymap.set("n", "r", function() output_buf() end, { buffer = b, nowait = true, desc = "Reload" })
  end
end

local function open_win(b)
  if valid_win() then
    api.nvim_win_set_buf(S.win, b)
  else
    if S.win and api.nvim_win_is_valid(S.win) then pcall(api.nvim_win_close, S.win, true) end
    S.win = api.nvim_open_win(b, true, { split = "below", win = -1, height = S.height })
  end
  local wo = vim.wo[S.win]
  wo.number, wo.relativenumber, wo.signcolumn, wo.statuscolumn, wo.foldcolumn = false, false, "no", "", "0"
  wo.winfixheight, wo.wrap, wo.list, wo.spell = true, false, false, false
  wo.cursorline = vim.bo[b].buftype ~= "terminal"
  wo.winbar = "%!v:lua.UiPanelBar()"
  wo.winhighlight = "Normal:PanelNormal,WinBar:PanelBar,WinBarNC:PanelBar"
end

function M.show(key)
  key = key or S.tab
  S.tab = key
  local b = BUILD[key]()
  prepare(b, key)
  open_win(b)
  api.nvim_set_current_win(S.win)
  if vim.bo[b].buftype == "terminal" then vim.cmd.startinsert() end
end

function M.hide()
  if valid_win() then
    S.height = api.nvim_win_get_height(S.win)
    pcall(api.nvim_win_close, S.win, true)
  end
  S.win = nil
end

function M.is_open() return valid_win() end

function M.toggle(key)
  if valid_win() and (key == nil or key == S.tab) then return M.hide() end
  M.show(key)
end

function M.cycle(dir)
  local i = 1
  for n, t in ipairs(M.tabs) do if t.key == S.tab then i = n end end
  i = (i - 1 + dir) % #M.tabs + 1
  M.show(M.tabs[i].key)
  if vim.bo.buftype == "terminal" then vim.cmd.stopinsert() end
end

function M.setup()
  local map = vim.keymap.set
  map("n", "<leader>j", function() M.toggle() end, { desc = "Bottom panel" })
  for _, lhs in ipairs({ "<C-/>", "<C-_>", "<C-`>" }) do
    map({ "n", "t" }, lhs, function() M.toggle("terminal") end, { desc = "Terminal (bottom panel)" })
  end
  -- PROBLEMS follows the diagnostics while it is on screen.
  api.nvim_create_autocmd("DiagnosticChanged", {
    group = api.nvim_create_augroup("ui_panel", { clear = true }),
    callback = vim.schedule_wrap(function()
      if valid_win() and S.tab == "problems" then problems_buf() end
    end),
  })
end

return M
