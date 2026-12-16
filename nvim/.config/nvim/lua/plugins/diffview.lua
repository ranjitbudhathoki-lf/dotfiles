-- Branch review (Lane tasks) with diffview.nvim. Logic: lua/review/*.lua.
--
-- Open:         <leader>gR pick a task (<CR> code only, <C-a> all files, <C-b> base)
--               <leader>L  Lane Inbox (all tasks of all repos)
-- File list:    <CR> open + go to new code   x mark read   f filter   F clear filter
--               ] next commit   [ previous commit   A all commits   i tree/list
-- Diff windows: <leader>rx mark read + next file   ]c [c next/previous change
--               <leader>rc note   <leader>ro open notes   <leader>ry copy notes for Lane
--               <leader>rS send notes to Lane (Claude fixes them)   <leader>rP open a PR
--               <leader>rv focus mode (one pane)   <leader>rk spec checklist
--               <leader>re explain   <leader>rq quiz   <leader>r? ask   (Review Buddy)
-- Both:         R reload   q close   <leader>rf code only/all   <leader>rs search files
local function core() return require("review.core") end
local function buddy() return require("review.buddy") end

local shared_keys = {
  { "n", "<leader>rs", function() core().search_files() end, { desc = "Review: search files" } },
  { "n", "<leader>r/", function() core().filter_files() end, { desc = "Review: filter file list" } },
  { { "n", "x" }, "<leader>rc", function() core().add_note() end, { desc = "Review: add note" } },
  { "n", "<leader>ro", function() core().open_notes() end, { desc = "Review: notes list" } },
  { "n", "<leader>ru", function() core().toggle_unread() end, { desc = "Review: unread files only" } },
  { "n", "<leader>rl", function() core().toggle_since_review() end, { desc = "Review: only changes since your review" } },
  { "n", "<leader>rw", function() core().toggle_whitespace() end, { desc = "Review: hide / show white space changes" } },
  { "n", "<leader>ry", function() core().copy_notes() end, { desc = "Review: copy notes for Lane" } },
  { "n", "<leader>rS", function() core().send_notes() end, { desc = "Review: send notes to Lane (Claude fixes them)" } },
  { "n", "<leader>rP", function() core().open_pr() end, { desc = "Review: approve and open a PR" } },
  { "n", "<leader>rv", function() require("review.focus").open() end, { desc = "Review: focus mode (one pane)" } },
  { "n", "<leader>rk", function() require("review.spec").toggle() end, { desc = "Review: spec checklist" } },
  { "n", "<leader>rf", function() core().toggle_code_only() end, { desc = "Review: code only / all files" } },
  { "n", "<leader>rn", function() core().step_commit(1) end, { desc = "Review: next commit" } },
  { "n", "<leader>rp", function() core().step_commit(-1) end, { desc = "Review: previous commit" } },
  { "n", "<leader>ra", function() core().step_commit(0) end, { desc = "Review: all commits" } },
  { "n", "R", function() core().reload() end, { desc = "Reload diff with newest commits" } },
  { "n", "q", "<cmd>DiffviewClose<cr>", { desc = "Close the review" } },
}

local view_keys = vim.list_extend({
  { "n", "<leader>rx", function() core().toggle_read(false) end, { desc = "Review: mark file read, go to next" } },
  { { "n", "x" }, "<leader>re", function() buddy().explain() end, { desc = "Review Buddy: explain this change" } },
  { "n", "<leader>rq", function() buddy().quiz() end, { desc = "Review Buddy: quiz me" } },
  { "n", "<leader>r?", function() buddy().ask() end, { desc = "Review Buddy: ask a question" } },
}, vim.deepcopy(shared_keys))

local panel_keys = vim.list_extend({
  { "n", "<cr>", function() core().open_and_focus() end, { desc = "Open the file and go to the new code" } },
  { "n", "x", function() core().toggle_read(true) end, { desc = "Mark file as read / unread" } },
  { "n", "f", function() core().filter_files() end, { desc = "Filter files by name" } },
  { "n", "F", function() core().clear_filter() end, { desc = "Clear the file filter" } },
  { "n", "u", function() core().toggle_unread() end, { desc = "Unread files only / all" } },
  -- s also replaces Diffview's "stage file", which would change the worktree's index.
  { "n", "s", function() core().toggle_since_review() end, { desc = "Only changes since your review" } },
  { "n", "w", function() core().toggle_whitespace() end, { desc = "Hide / show white space changes" } },
  { "n", "]", function() core().step_commit(1) end, { desc = "Next commit" } },
  { "n", "[", function() core().step_commit(-1) end, { desc = "Previous commit" } },
  { "n", "A", function() core().step_commit(0) end, { desc = "All commits" } },
}, vim.deepcopy(shared_keys))

-- ---------------------------------------------------------------------------
-- Diff window look (VS Code style). Colors: Review* groups in plugins/ui-ide.lua.
-- ---------------------------------------------------------------------------

-- A thin color bar on changed lines: red on OLD, green on NEW.
-- Only the NEW side has line numbers (the OLD numbers are rarely useful).
function _G.ReviewStatusColumn()
  -- g:statusline_winid is the window being drawn (not always the current one).
  local win = vim.g.statusline_winid or 0
  local old = vim.w[win].review_side == "a"
  if vim.v.virtnum ~= 0 then return old and "  " or "%=    " end
  local bar = " "
  local lnum = vim.v.lnum
  if vim.api.nvim_win_call(win, function() return vim.fn.diff_hlID(lnum, 1) end) ~= 0 then
    bar = (old and "%#ReviewBarDel#" or "%#ReviewBarAdd#") .. "▎%*"
  end
  if old then return bar .. " " end
  -- Relative numbers (on by default; <leader>uL toggles them). The cursor line
  -- shows its real number.
  local rel = vim.v.relnum
  if vim.wo[win].relativenumber and rel ~= 0 then return "%=" .. rel .. " " .. bar .. " " end
  return "%=%l " .. bar .. " "
end

-- Things a review turns off, and turns on again when you leave it:
-- the tab bar (the file list shows the task), sticky scroll (it would cover
-- lines on one side only), and indent guides in diff windows (they draw over
-- the "··· N unchanged lines" rows).
local saved = {}
local function review_ui(on)
  if on then
    vim.o.showtabline = 0
    local ok, tsc = pcall(require, "treesitter-context")
    if ok and saved.tsc == nil then
      saved.tsc = tsc.enabled()
      tsc.disable()
    end
  else
    vim.o.showtabline = 2 -- the normal value (plugins/ui-ide.lua)
    local ok, tsc = pcall(require, "treesitter-context")
    if ok and saved.tsc then tsc.enable() end
    saved = {}
  end
end
local indent_off = {}

function _G.ReviewFoldText()
  local n = vim.v.foldend - vim.v.foldstart + 1
  return "  ··· " .. n .. " unchanged lines ···"
end

local WINHL = {
  a = "DiffAdd:ReviewDelLine,DiffChange:ReviewDelLine,DiffText:ReviewDelWord,DiffDelete:ReviewFiller,Folded:ReviewFold",
  b = "DiffAdd:ReviewAddLine,DiffChange:ReviewAddLine,DiffText:ReviewAddWord,DiffDelete:ReviewFiller,Folded:ReviewFold",
}

return {
  "sindrets/diffview.nvim",
  -- The Lane Inbox and scripts call these commands directly, so they must load the plugin.
  cmd = { "DiffviewOpen", "DiffviewClose", "DiffviewFileHistory", "DiffviewToggleFiles", "DiffviewRefresh" },
  init = function()
    -- "Lane finished a task" notifications. Starts after Neovim is ready.
    vim.api.nvim_create_autocmd("User", {
      pattern = "VeryLazy",
      once = true,
      callback = function() require("review.toast").start() end,
    })
  end,
  config = function(_, opts)
    package.loaded["diffview.scene.views.diff.render"] = require("review.panel_render")
    require("review.groups").setup()
    require("diffview").setup(opts)
  end,
  keys = {
    {
      "<leader>gR",
      function()
        core().pick_branch(function(item, base, all)
          core().open_diff({ base = base, base_label = item.base_label, branch = item.branch, path = item.path, title = item.title }, not all)
        end)
      end,
      desc = "Review branch diff",
    },
    {
      "<leader>gC",
      function()
        core().pick_branch(function(item, base) vim.cmd("DiffviewFileHistory --range=" .. base .. ".." .. item.branch) end)
      end,
      desc = "Review branch commits",
    },
    { "<leader>L", function() require("review.inbox").open() end, desc = "Lane Inbox" },
    { "<leader>rt", function() require("review.inbox").sidebar_toggle() end, desc = "Lane tasks sidebar" },
  },
  opts = {
    enhanced_diff_hl = true,
    show_help_hints = false,
    icons = { folder_closed = "", folder_open = "" },
    signs = { fold_closed = "", fold_open = "" },
    view = {
      default = { layout = "diff2_horizontal", winbar_info = true },
      file_history = { winbar_info = true },
    },
    file_panel = {
      win_config = {
        width = 38,
        win_opts = { statuscolumn = "", signcolumn = "no", number = false, relativenumber = false, foldcolumn = "0" },
      },
      listing_style = "tree", -- grouped tree (press i for a flat list)
    },
    keymaps = {
      view = view_keys,
      file_panel = panel_keys,
    },
    hooks = {
      view_enter = function() review_ui(true) end,
      view_leave = function() review_ui(false) end,
      view_closed = function()
        review_ui(false)
        require("review.notes").close()
        if vim.g.review_iwhite then
          vim.opt.diffopt:remove("iwhiteall")
          vim.g.review_iwhite = false
        end
        require("review.core").clear_notes_marks()
        for buf in pairs(indent_off) do
          if vim.api.nvim_buf_is_valid(buf) then vim.b[buf].snacks_indent = nil end
        end
        indent_off = {}
      end,
      diff_buf_win_enter = function(bufnr, winid, ctx)
        local wo = vim.wo[winid]
        -- Again here: the dashboard restores its own saved value when the review opens.
        if require("diffview.lib").get_current_view() then vim.o.showtabline = 0 end
        wo.relativenumber = vim.go.relativenumber
        wo.number = true
        if vim.b[bufnr].snacks_indent == nil then
          vim.b[bufnr].snacks_indent = false
          indent_off[bufnr] = true
        end
        wo.cursorline = true
        wo.wrap = false
        wo.spell = false
        wo.signcolumn = "no"
        wo.foldcolumn = "0"
        wo.fillchars = "diff: ,eob: ,fold: "
        wo.foldtext = "v:lua.ReviewFoldText()"
        wo.statuscolumn = "%!v:lua.ReviewStatusColumn()"
        -- LazyVim turns on wrap and spell for Markdown when the buffer loads.
        vim.api.nvim_create_autocmd("BufWinEnter", {
          buffer = bufnr,
          once = true,
          callback = function()
            if vim.api.nvim_win_is_valid(winid) and vim.api.nvim_win_get_buf(winid) == bufnr then
              vim.wo[winid].wrap, vim.wo[winid].spell = false, false
            end
          end,
        })

        local side = ctx and ctx.symbol
        if side ~= "a" and side ~= "b" then return end
        vim.w[winid].review_side = side
        wo.winhighlight = WINHL[side]

        local v = require("diffview.lib").get_current_view()
        if not (v and v.lane) then return end
        local f = v.cur_layout and v.cur_layout[side] and v.cur_layout[side].file
        local r = v.lane
        -- Title bar: " OLD  routes.tsx  src/app/router" and, on NEW, the commit and hunk.
        local path = f and f.path or ""
        local name = vim.fn.fnamemodify(path, ":t"):gsub("%%", "%%%%")
        local dir = vim.fn.fnamemodify(path, ":h"):gsub("%%", "%%%%")
        local pill = side == "a" and "%#ReviewOldPill# OLD%*" or "%#ReviewNewPill# NEW%*"
        local right = ""
        if side == "b" then
          local c = r.commit and r.commits[r.commit]
          right = "%=" .. (c and ("%#ReviewWinbar#commit " .. r.commit .. "/" .. #r.commits .. "  %*") or "") .. "%{%v:lua.ReviewHunk()%}"
        end
        wo.winbar = pill .. "  %#ReviewWinbarRef#" .. name .. "%*  %<%#ReviewWinbar#" .. (dir ~= "." and dir or "") .. "%*" .. right

        if f and f.path then require("review.core").show_notes(bufnr, side, f.path) end
      end,
    },
  },
}
