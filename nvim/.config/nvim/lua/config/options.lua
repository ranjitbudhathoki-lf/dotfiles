-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- Every popup (hover, signature, diagnostics, and plugins that follow it) gets
-- the same rounded border.
vim.o.winborder = "rounded"

-- Cursor shape and color by mode: block in normal, green bar in insert,
-- mauve block in visual, red underline in replace. Colors: lua/ui/colors.lua.
vim.o.guicursor = table.concat({
  "n-c-sm:block-CursorNormal",
  "v:block-CursorVisual",
  "i-ci-ve:ver25-CursorInsert",
  "r-cr-o:hor20-CursorReplace",
}, ",")

-- Folded code: the first line, then "··· 12 lines" (the same style as the review).
function _G.EditorFoldText()
  local first = vim.fn.getline(vim.v.foldstart):gsub("\t", string.rep(" ", vim.bo.tabstop))
  return first .. "  ··· " .. (vim.v.foldend - vim.v.foldstart) .. " lines"
end
vim.o.foldtext = "v:lua.EditorFoldText()"
vim.opt.fillchars:append({ fold = " " })
