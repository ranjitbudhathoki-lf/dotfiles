-- Pinned files, per folder. <leader>p pins (or unpins) the current file.
-- <leader>1 .. <leader>4 open pinned file 1 .. 4. <leader>P lists the pins.
-- Stored in stdpath("data")/pins.json as { [cwd] = { path, ... } }.
local M = {}

local FILE = vim.fn.stdpath("data") .. "/pins.json"

local function read_all()
  local f = io.open(FILE, "r")
  if not f then return {} end
  local ok, data = pcall(vim.json.decode, f:read("*a"))
  f:close()
  return ok and type(data) == "table" and data or {}
end

local function write_all(data)
  vim.fn.mkdir(vim.fn.fnamemodify(FILE, ":h"), "p")
  local f = assert(io.open(FILE, "w"))
  f:write(vim.json.encode(data))
  f:close()
end

function M.list()
  return read_all()[vim.fn.getcwd()] or {}
end

local function short(p) return vim.fn.fnamemodify(p, ":~:.") end

function M.toggle()
  local path = vim.api.nvim_buf_get_name(0)
  if path == "" or vim.bo.buftype ~= "" then return vim.notify("Not a file", vim.log.levels.WARN) end
  path = vim.fn.fnamemodify(path, ":p")
  local data = read_all()
  local cwd = vim.fn.getcwd()
  local pins = data[cwd] or {}
  for i, p in ipairs(pins) do
    if p == path then
      table.remove(pins, i)
      data[cwd] = #pins > 0 and pins or nil
      write_all(data)
      return vim.notify("Unpinned " .. short(path))
    end
  end
  table.insert(pins, path)
  data[cwd] = pins
  write_all(data)
  vim.notify(("Pinned %s as %d%s"):format(short(path), #pins, #pins > 4 and " (only 1-4 have keys)" or ""))
end

function M.jump(n)
  local p = M.list()[n]
  if not p then return vim.notify("No pin " .. n .. " (<leader>p pins the current file)", vim.log.levels.WARN) end
  vim.cmd.edit(vim.fn.fnameescape(p))
end

function M.show()
  local pins = M.list()
  if #pins == 0 then return vim.notify("No pins in this folder (<leader>p pins the current file)") end
  local lines = {}
  for i, p in ipairs(pins) do table.insert(lines, i .. "  " .. short(p)) end
  vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO, { title = "Pins" })
end

return M
