-- Autocommands.
local group = vim.api.nvim_create_augroup("next", { clear = true })
local au = function(ev, opts)
  opts.group = group
  vim.api.nvim_create_autocmd(ev, opts)
end

-- Cursorline only in the active window, so you see at once which split has focus.
au({ "WinEnter", "BufWinEnter" }, {
  callback = function()
    if vim.w.auto_cursorline ~= false and vim.bo.buftype == "" then vim.wo.cursorline = true end
  end,
})
au("WinLeave", {
  callback = function()
    if vim.bo.buftype == "" and not vim.wo.diff then vim.wo.cursorline = false end
  end,
})

-- Open a file at the line where you left it.
au("BufReadPost", {
  callback = function(ev)
    local ft = vim.bo[ev.buf].filetype
    if ft == "gitcommit" or vim.b[ev.buf].last_loc_done then return end
    vim.b[ev.buf].last_loc_done = true
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- Treesitter highlighting for every file type that has a parser.
-- The first query compile of a language costs 20-80 ms. During startup it waits
-- until the first screen is drawn (regex syntax shows until then).
au("FileType", {
  callback = function(ev)
    local bt = vim.bo[ev.buf].buftype
    if bt ~= "" and bt ~= "help" and bt ~= "nowrite" then return end
    local lang = vim.treesitter.language.get_lang(ev.match) or ev.match
    local function start()
      if vim.api.nvim_buf_is_valid(ev.buf) then pcall(vim.treesitter.start, ev.buf, lang) end
    end
    if vim.v.vim_did_enter == 1 then start() else vim.defer_fn(start, 1) end
  end,
})

-- Short flash on yank.
au("TextYankPost", { callback = function() vim.hl.on_yank({ timeout = 150 }) end })

-- Check for file changes on disk (agents edit files outside Neovim).
au({ "FocusGained", "TermClose", "TermLeave" }, {
  callback = function()
    if vim.o.buftype ~= "nofile" then vim.cmd("checktime") end
  end,
})

-- Close helper windows with q.
au("FileType", {
  pattern = { "help", "qf", "checkhealth", "man", "lspinfo", "notify", "git" },
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = ev.buf, silent = true, desc = "Close" })
  end,
})

-- Keep the split sizes equal when the terminal (or tmux pane) changes size.
au("VimResized", { callback = function() vim.cmd("tabdo wincmd =") end })

-- No file given: open the last file of this folder (from :oldfiles). Else an empty buffer.
au("VimEnter", {
  nested = true,
  callback = function()
    if vim.fn.argc(-1) > 0 or vim.g.started_with_stdin then return end
    if vim.api.nvim_buf_get_name(0) ~= "" or vim.bo.modified or vim.api.nvim_buf_line_count(0) > 1 then return end
    local cwd = vim.fn.getcwd() .. "/"
    for _, f in ipairs(vim.v.oldfiles) do
      if f:sub(1, #cwd) == cwd and vim.fn.filereadable(f) == 1 and not f:match("/%.git/") then
        vim.cmd.edit(vim.fn.fnameescape(f))
        return
      end
    end
  end,
})
au("StdinReadPre", { callback = function() vim.g.started_with_stdin = true end })
