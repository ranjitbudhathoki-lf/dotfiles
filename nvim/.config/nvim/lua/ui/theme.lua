-- The shared theme (Ghostty, tmux, prompt, fzf, Neovim). The "theme" command
-- writes the theme id to ~/.local/state/theme/current. Neovim reads it at startup
-- and watches the file, so every open Neovim changes when the theme changes.
-- Themes: ~/.config/theme/themes/<id>.sh (12 colors plus the Neovim colorscheme name).
local M = {}

local home = vim.env.HOME
local STATE = (vim.env.XDG_STATE_HOME or (home .. "/.local/state")) .. "/theme"
local THEMES = home .. "/.config/theme/themes"
local DEFAULT = "tokyonight"

M.applied = nil -- the id this Neovim shows now

function M.current()
  local f = io.open(STATE .. "/current", "r")
  if not f then return DEFAULT end
  local id = vim.trim(f:read("*a") or "")
  f:close()
  return id ~= "" and id or DEFAULT
end

-- The theme file as a table: name, mode, nvim, bg, fg, acc, ... (see the files).
local cache = {}
function M.load(id)
  if cache[id] then return cache[id] end
  local f = io.open(THEMES .. "/" .. id .. ".sh", "r")
  if not f then return nil end
  local t = { id = id }
  for line in f:lines() do
    local k, v = line:match("^([%w_]+)=(.*)$")
    if k then t[k] = v:gsub('^"(.*)"$', "%1") end
  end
  f:close()
  cache[id] = t
  return t
end

local function rgb(h) return tonumber(h:sub(2, 3), 16), tonumber(h:sub(4, 5), 16), tonumber(h:sub(6, 7), 16) end
-- fg over bg; a = 0..1 (the share of fg).
function M.blend(fg, bg, a)
  local r1, g1, b1 = rgb(fg)
  local r2, g2, b2 = rgb(bg)
  local function m(x, y) return math.floor(x * a + y * (1 - a) + 0.5) end
  return string.format("#%02x%02x%02x", m(r1, r2), m(g1, g2), m(b1, b2))
end

-- A palette with Catppuccin's color names, made from the 12 theme colors.
-- lua/ui/colors.lua uses these names, so it works with every theme.
function M.palette(t)
  t = t or M.load(M.applied or M.current()) or M.load(DEFAULT)
  if t.nvim and t.nvim:match("^catppuccin") then
    local ok, pals = pcall(require, "catppuccin.palettes")
    if ok then
      local flavour = t.nvim:match("^catppuccin%-(%w+)") or "mocha"
      local okp, p = pcall(pals.get_palette, flavour)
      if okp and p then return p end
    end
  end
  local b = M.blend
  return {
    base = t.bg, mantle = t.bgd, crust = t.mode == "light" and t.bg or t.bgd,
    surface0 = t.hl, surface1 = b(t.dim, t.hl, 0.25), surface2 = b(t.dim, t.hl, 0.5),
    overlay0 = b(t.dim, t.bg, 0.8), overlay1 = t.dim, overlay2 = b(t.fg, t.dim, 0.3),
    subtext0 = b(t.fg, t.dim, 0.55), subtext1 = b(t.fg, t.dim, 0.75), text = t.fg,
    rosewater = t.fg, flamingo = t.acc2, pink = t.acc2, mauve = t.acc2,
    red = t.err, maroon = t.err, peach = t.warn, yellow = t.y, green = t.ok,
    teal = t.cy, sky = t.cy, sapphire = t.cy, blue = t.acc, lavender = t.acc,
  }
end

-- Our own groups (review, Inbox, panel, ...) after every colorscheme load.
local function set_groups()
  local ok, colors = pcall(require, "ui.colors")
  if not ok then return end
  for name, spec in pairs(colors.groups(M.palette())) do vim.api.nvim_set_hl(0, name, spec) end
end

function M.apply(id)
  local t = M.load(id) or M.load(DEFAULT)
  M.applied = t.id
  vim.o.background = t.mode == "light" and "light" or "dark"
  local ok, err = pcall(vim.cmd.colorscheme, t.nvim)
  if not ok then
    vim.notify("theme: colorscheme " .. t.nvim .. " failed: " .. tostring(err), vim.log.levels.WARN)
    pcall(vim.cmd.colorscheme, "tokyonight-night")
  end
  -- lualine keeps a theme table: rebuild it with the new colors.
  -- Only when lualine is loaded already (a require here would load it too early).
  local lualine = package.loaded["lualine"]
  if lualine and M.lualine_theme then
    local cfg = lualine.get_config()
    cfg.options.theme = M.lualine_theme()
    lualine.setup(cfg)
  end
end

local watcher
local function watch()
  if watcher then return end
  vim.fn.mkdir(STATE, "p")
  watcher = vim.uv.new_fs_event()
  local timer = vim.uv.new_timer()
  watcher:start(STATE, {}, function(_, fname)
    if fname ~= "current" then return end
    timer:stop()
    timer:start(80, 0, vim.schedule_wrap(function()
      local id = M.current()
      if id ~= M.applied then M.apply(id) end
    end))
  end)
end

-- LazyVim calls this as the colorscheme (plugins/colorschemes.lua).
function M.setup()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("ui_theme_groups", { clear = true }),
    callback = set_groups,
  })
  M.apply(M.current())
  watch()
end

-- The picker in a float (the same picker as "theme" in the shell).
function M.pick()
  Snacks.terminal("theme", { win = { position = "float", width = 70, height = 18, border = "rounded", title = " theme " }, interactive = true, auto_close = true })
end

return M
