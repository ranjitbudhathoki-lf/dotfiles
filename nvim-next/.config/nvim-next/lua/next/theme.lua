-- The shared theme. The "theme" shell command writes the theme id to
-- $XDG_STATE_HOME/theme/current. This module reads that id, then the theme file
-- <id>.sh (key=value lines), and applies the "palette" colorscheme (colors/palette.lua).
-- It watches the state folder, so a theme change in the shell changes Neovim at once.
--
-- Theme file search order:
--   1. $NVIM_NEXT_THEME_DIR/<id>.sh   (for tests)
--   2. ~/.config/theme/themes/<id>.sh
--   3. ~/dotfiles-next/theme/.config/theme/themes/<id>.sh   (new themes, before the switch)
local M = {}

local home = vim.env.HOME
local DEFAULT = "slate"
-- Used when no theme file can be read at all.
local FALLBACK = {
  id = "fallback", name = "Fallback", mode = "dark", style = "color",
  bg = "#2a2b2f", bgd = "#202124", hl = "#3a3b41", fg = "#e6e6e6", dim = "#8b8d93",
  acc = "#c6a8ff", acc2 = "#8ab4f8", warn = "#fbbc6b", ok = "#81c995", err = "#f28b82",
  y = "#fdd663", cy = "#78d9ec",
}
local KEYS = { "bg", "bgd", "hl", "fg", "dim", "acc", "acc2", "warn", "ok", "err", "y", "cy" }

M.applied = nil -- the theme table this Neovim shows now

function M.state_dir() return (vim.env.XDG_STATE_HOME or (home .. "/.local/state")) .. "/theme" end

local function theme_dirs()
  local dirs = {}
  if vim.env.NVIM_NEXT_THEME_DIR and vim.env.NVIM_NEXT_THEME_DIR ~= "" then table.insert(dirs, vim.env.NVIM_NEXT_THEME_DIR) end
  local xdg = vim.env.XDG_CONFIG_HOME or (home .. "/.config")
  table.insert(dirs, xdg .. "/theme/themes")
  table.insert(dirs, home .. "/dotfiles-next/theme/.config/theme/themes")
  return dirs
end

function M.current()
  local f = io.open(M.state_dir() .. "/current", "r")
  if not f then return DEFAULT end
  local id = vim.trim(f:read("*a") or "")
  f:close()
  return id ~= "" and id or DEFAULT
end

-- The theme file as a table: id, name, mode, style, and the 12 colors.
function M.load(id)
  for _, dir in ipairs(theme_dirs()) do
    local f = io.open(dir .. "/" .. id .. ".sh", "r")
    if f then
      local t = { id = id }
      for line in f:lines() do
        local k, v = line:match("^%s*([%w_]+)=(.*)$")
        if k then
          v = vim.trim(v):gsub('^"(.*)"$', "%1"):gsub("^'(.*)'$", "%1")
          t[k] = v
        end
      end
      f:close()
      local ok = true
      for _, key in ipairs(KEYS) do
        if not (t[key] and t[key]:match("^#%x%x%x%x%x%x$")) then ok = false end
      end
      if ok then
        t.mode = t.mode == "light" and "light" or "dark"
        t.style = (t.style and t.style ~= "") and t.style or "color"
        return t
      end
    end
  end
  return nil
end

local function rgb(h) return tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16) end
-- fg over bg; a = 0..1 (the share of fg).
function M.blend(fg, bg, a)
  local r1, g1, b1 = rgb(fg)
  local r2, g2, b2 = rgb(bg)
  local function m(x, y) return math.floor(x * a + y * (1 - a) + 0.5) end
  return string.format("#%02x%02x%02x", m(r1, r2), m(g1, g2), m(b1, b2))
end

-- The theme to show: the applied one, else the current one, else the fallback.
function M.get()
  return M.applied or M.load(M.current()) or M.load(DEFAULT) or FALLBACK
end

-- Apply theme <id> (default: the id in the state file).
function M.apply(id)
  local t = M.load(id or M.current())
  if not t then
    vim.notify("theme: no theme file for '" .. tostring(id or M.current()) .. "'", vim.log.levels.WARN)
    t = M.applied or M.load(DEFAULT) or FALLBACK
  end
  M.applied = t
  vim.cmd.colorscheme("palette")
end

local watcher, timer
function M.watch()
  if watcher then return end
  local dir = M.state_dir()
  vim.fn.mkdir(dir, "p")
  watcher = vim.uv.new_fs_event()
  timer = vim.uv.new_timer()
  watcher:start(dir, {}, function(err, fname)
    if err or fname ~= "current" then return end
    timer:stop()
    timer:start(80, 0, vim.schedule_wrap(function()
      local id = M.current()
      if not M.applied or id ~= M.applied.id then M.apply(id) end
    end))
  end)
end

function M.setup()
  M.apply()
  M.watch()
end

-- The theme picker of the shell, in a float.
function M.pick()
  Snacks.terminal("theme", {
    win = { position = "float", width = 70, height = 18, border = "single", title = " theme " },
    interactive = true,
    auto_close = true,
  })
end

return M
