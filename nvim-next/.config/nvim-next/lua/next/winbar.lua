-- The path line at the top of a file window:
--   frontend / src / pages / interview / EvaluationPage.tsx ●
-- Folders are dim, the file name is normal, the dot shows unsaved changes.
-- Only normal file windows get it. Pickers, floats, diff windows, Diffview,
-- oil and terminals do not. A winbar that another plugin set stays as it is.
local M = {}

local EXPR = "%{%v:lua.require'next.winbar'.render()%}"

local function esc(s) return (s:gsub("%%", "%%%%")) end

function M.render()
  local win = vim.g.statusline_winid or vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" then return "" end
  local rel = vim.fn.fnamemodify(name, ":~:.")
  local parts = vim.split(rel, "/", { plain = true })
  local file = table.remove(parts)
  local active = win == vim.api.nvim_get_current_win()
  local out = { "%<" }
  for _, p in ipairs(parts) do
    table.insert(out, "%#NextWinbarDir#" .. esc(p) .. "%#NextWinbarSep# / ")
  end
  table.insert(out, (active and "%#NextWinbarFile#" or "%#NextWinbarDir#") .. esc(file))
  if vim.bo[buf].modified then table.insert(out, " %#NextWinbarMod#●") end
  if vim.bo[buf].readonly or not vim.bo[buf].modifiable then table.insert(out, " %#NextWinbarDir#[read only]") end
  table.insert(out, "%*")
  return table.concat(out)
end

-- Should this window show the path line?
local function wanted(win)
  if not vim.api.nvim_win_is_valid(win) then return false end
  if vim.api.nvim_win_get_config(win).relative ~= "" then return false end -- float
  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].buftype ~= "" then return false end
  if vim.wo[win].diff then return false end
  local ft = vim.bo[buf].filetype
  if ft == "oil" or ft:match("^Diffview") or ft:match("^snacks") or ft == "gitcommit" then return false end
  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" or name:match("^%w+://") then return false end
  if vim.t[vim.api.nvim_win_get_tabpage(win)].review_focus then return false end
  return true
end

function M.update(win)
  win = win or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) then return end
  local cur = vim.wo[win].winbar
  if wanted(win) then
    if cur == "" then vim.wo[win].winbar = EXPR end
  elseif cur == EXPR then
    vim.wo[win].winbar = ""
  end
end

function M.setup()
  vim.api.nvim_create_autocmd({ "BufWinEnter", "WinEnter", "FileType", "TermOpen", "OptionSet" }, {
    group = vim.api.nvim_create_augroup("next_winbar", { clear = true }),
    callback = function(ev)
      if ev.event == "OptionSet" and ev.match ~= "diff" then return end
      M.update()
    end,
  })
end

return M
