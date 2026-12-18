-- Lane data for the review tools: tasks, base branches, test results, and the
-- review state (files read, notes). Only reads Lane's files; never changes them.
--
-- Lane writes, in each task worktree:
--   docs/features/<feature>/tasks/<task-id>/task.yaml        status, base_ref
--   docs/features/<feature>/tasks/<task-id>/behavior-spec.md  first heading = title
--   docs/features/<feature>/tasks/<task-id>/verification.md   test summary, flags
-- The review tools write, in <git common dir>/reviews/ (never committed):
--   <branch>.md          review notes            (plugins/diffview.lua)
--   <branch>.read.json   files marked as read    (this file)
--   <branch>.sent        time the notes were last copied for Lane
--   <branch>.sent_sha    branch head at that time ("since your review")
local M = {}

local uv = vim.uv

-- Files that are not code. They go in the "Docs & Lane" group and are hidden in
-- code-only mode.
M.PAPERWORK = { "docs/" }

local function read(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local s = f:read("*a")
  f:close()
  return s
end
M.read_file = read

local function write(path, s)
  vim.fn.mkdir(vim.fn.fnamemodify(path, ":h"), "p")
  local f = assert(io.open(path, "w"))
  f:write(s)
  f:close()
end

-- Run git commands in parallel. Each item is { cwd, args }. Returns a list of
-- output strings (trimmed), or false for a failed command.
function M.git_many(cmds)
  local jobs, out = {}, {}
  for i, c in ipairs(cmds) do
    jobs[i] = vim.system(vim.list_extend({ "git", "-C", c[1] }, c[2]), { text = true })
  end
  for i, j in ipairs(jobs) do
    local r = j:wait()
    out[i] = r.code == 0 and vim.trim(r.stdout or "") or false
  end
  return out
end

function M.git(cwd, args)
  return M.git_many({ { cwd, args } })[1]
end

-- ---------------------------------------------------------------------------
-- Task files
-- ---------------------------------------------------------------------------

-- The Lane task folder of a worktree, or nil.
function M.task_dir(worktree)
  local id = vim.fn.fnamemodify(worktree, ":t")
  local hits = vim.fn.glob(worktree .. "/docs/features/*/tasks/" .. id, false, true)
  return hits[1]
end

local function yaml_value(text, key)
  local v = text and text:match("\n" .. key .. ":%s*([^\n#]*)") or text and text:match("^" .. key .. ":%s*([^\n#]*)")
  if not v then return nil end
  v = vim.trim(v):gsub('^"(.*)"$', "%1"):gsub("^'(.*)'$", "%1")
  return v ~= "" and v or nil
end

-- { id, dir, status, base_ref, title, tests = { passed, failed, text }, flags }
function M.task_info(worktree)
  local dir = M.task_dir(worktree)
  if not dir then return nil end
  local info = { id = vim.fn.fnamemodify(dir, ":t"), dir = dir }
  local yaml = read(dir .. "/task.yaml")
  info.status = yaml_value(yaml, "status")
  info.base_ref = yaml_value(yaml, "base_ref")

  local spec = read(dir .. "/behavior-spec.md") or ""
  local heading = spec:match("^#%s*([^\n]+)") or spec:match("\n#%s*([^\n]+)")
  if heading then
    -- "Behavior Spec — T-x: Client Interview API" -> "Client Interview API"
    info.title = heading:match(":%s*(.+)$") or heading
  end
  -- Lane leaves template placeholders such as "<short title>" in unfinished docs.
  local function placeholder(t) return t and t:match("^%s*<.*>%s*$") end
  if placeholder(info.title) then info.title = nil end
  if not info.title then
    -- No behavior spec (chores, fixes): the first heading of the feature document
    -- (SPEC.md, CHORE.md, ...). "Plan 0091 — PROJ-349: Login fixes" -> "PROJ-349: Login fixes"
    local feature = vim.fn.fnamemodify(dir, ":h:h")
    for _, f in ipairs(vim.fn.glob(feature .. "/*.md", false, true)) do
      local text = read(f) or ""
      local h = text:match("\n#%s+([^\n]+)") or text:match("^#%s+([^\n]+)")
      if h then
        info.title = h:gsub("^%a+%s+%d+%s*[—%-]+%s*", "")
        break
      end
    end
  end
  if placeholder(info.title) then info.title = nil end

  local ver = read(dir .. "/verification.md")
  if ver then
    local line = ver:match("[^\n]*%d+ passed[^\n]*")
    if line then
      info.tests = {
        passed = tonumber(line:match("(%d+) passed")),
        failed = tonumber(line:match("(%d+) failed")) or 0,
      }
    end
    local n = 0
    for _ in ver:gmatch("FLAG F%d+") do n = n + 1 end
    info.flags = n
  end
  return info
end

-- The base for a branch from Lane's task.yaml (base_ref), if that ref exists.
-- Returns "PROJ-180" or "origin/PROJ-180", or nil.
function M.lane_base(worktree)
  local t = worktree and M.task_info(worktree)
  if not (t and t.base_ref) then return nil end
  local r = M.git_many({
    { worktree, { "rev-parse", "--verify", "--quiet", t.base_ref .. "^{commit}" } },
    { worktree, { "rev-parse", "--verify", "--quiet", "origin/" .. t.base_ref .. "^{commit}" } },
  })
  if r[1] then return t.base_ref end
  if r[2] then return "origin/" .. t.base_ref end
  return nil
end

-- The commit where the task branch was created, from the branch reflog
-- ("branch: Created from ..."). Lane merges a finished task into base_ref, so
-- base_ref...branch is empty after that. start...branch still shows exactly the
-- task's own work. Returns the full sha, or nil (reflog expired or missing).
function M.task_start(cwd, branch)
  local out = M.git(cwd, { "reflog", "show", "--format=%H%x09%gs", "refs/heads/" .. branch })
  if not out or out == "" then return nil end
  local last = out:match("([^\n]+)$")
  local sha, msg = last:match("^(%x+)\t(.*)$")
  if not (sha and msg and msg:match("^branch: Created from")) then return nil end
  -- The start must be an ancestor of the branch, and the task must have commits on top.
  local r = M.git_many({
    { cwd, { "merge-base", "--is-ancestor", sha, "refs/heads/" .. branch } },
    { cwd, { "rev-list", "--count", sha .. ".." .. "refs/heads/" .. branch } },
  })
  if r[1] == false or (tonumber(r[2] or "") or 0) == 0 then return nil end
  return sha
end

-- The base for reviewing a Lane task:
--   1. the commit where the task started (from the reflog), on base_ref
--   2. base_ref from task.yaml, if the branch still has commits on top of it
-- Returns base (ref or sha), label for display, or nil if this is not a Lane task.
function M.task_base(worktree, branch)
  local t = M.task_info(worktree)
  if not t then return nil end
  local start = M.task_start(worktree, branch)
  if start then
    local name = t.base_ref and not t.base_ref:match("^%x+$") and t.base_ref or "start"
    return start, name .. " @ " .. start:sub(1, 7)
  end
  local ref = t.base_ref and M.lane_base(worktree)
  if ref then return ref, ref end
  return nil
end

-- task_base for many worktrees of one repo at once, with few processes:
-- one for-each-ref for all refs, the reflog files read directly, then one
-- rev-list per task (in parallel). Same result as task_base for each worktree.
-- list = { { path, branch }, ... }. Returns ({ [i] = { base, label } or false }, { [i] = task_info }).
function M.task_bases(list)
  local tasks, out = {}, {}
  local cwd
  for i, w in ipairs(list) do
    local t = w.path and M.task_info(w.path)
    if t then tasks[i] = t; cwd = cwd or w.path end
  end
  if not cwd then return out, tasks end

  local common = M.git(cwd, { "rev-parse", "--path-format=absolute", "--git-common-dir" })
  local refs = {}
  for r in (M.git(cwd, { "for-each-ref", "--format=%(refname)" }) or ""):gmatch("[^\n]+") do refs[r] = true end
  local function ref_exists(name)
    if name:match("^%x+$") and #name >= 7 then
      return M.git(cwd, { "rev-parse", "--verify", "--quiet", name .. "^{commit}" }) ~= false
    end
    return refs["refs/heads/" .. name] or refs["refs/tags/" .. name] or refs["refs/remotes/" .. name] or false
  end

  -- Where each task started: the first line of the branch reflog file
  -- ("<old> <new> <who> <time> <tz>\tbranch: Created from ...").
  local starts, cmds = {}, {}
  for i in pairs(tasks) do
    local f = common and io.open(common .. "/logs/refs/heads/" .. list[i].branch, "r")
    local first = f and f:read("*l")
    if f then f:close() end
    local sha, msg = (first or ""):match("^%x+ (%x+) [^\t]*\t(.*)$")
    if sha and msg:match("^branch: Created from") then
      table.insert(cmds, { list[i].path, { "rev-list", "--left-right", "--count", sha .. "...refs/heads/" .. list[i].branch } })
      starts[i] = { sha = sha, at = #cmds }
    end
  end
  local res = M.git_many(cmds)

  for i, t in pairs(tasks) do
    local st = starts[i]
    -- The start must be an ancestor of the branch (left = 0), with commits on top (right > 0).
    local l, r = (st and res[st.at] or ""):match("^(%d+)%s+(%d+)$")
    if st and l == "0" and tonumber(r) > 0 then
      local name = t.base_ref and not t.base_ref:match("^%x+$") and t.base_ref or "start"
      out[i] = { st.sha, name .. " @ " .. st.sha:sub(1, 7) }
    elseif t.base_ref and ref_exists(t.base_ref) then
      out[i] = { t.base_ref, t.base_ref }
    elseif t.base_ref and ref_exists("origin/" .. t.base_ref) then
      out[i] = { "origin/" .. t.base_ref, "origin/" .. t.base_ref }
    else
      out[i] = false
    end
  end
  return out, tasks
end

-- ---------------------------------------------------------------------------
-- Review state: files read, notes
-- ---------------------------------------------------------------------------

local common_dir_cache = {}
function M.reviews_dir(cwd)
  cwd = cwd or vim.fn.getcwd()
  if not common_dir_cache[cwd] then
    local d = M.git(cwd, { "rev-parse", "--path-format=absolute", "--git-common-dir" })
    if not d then return nil end
    common_dir_cache[cwd] = d .. "/reviews"
  end
  return common_dir_cache[cwd]
end

local function safe(branch) return (branch:gsub("[/\\]", "_")) end

function M.notes_path(branch, cwd)
  local d = M.reviews_dir(cwd)
  return d and (d .. "/" .. safe(branch) .. ".md")
end

local function read_path(branch, cwd)
  local d = M.reviews_dir(cwd)
  return d and (d .. "/" .. safe(branch) .. ".read.json")
end

-- A file's signature: size and modification time of the worktree copy, or
-- "gone" if the file does not exist. If Lane changes a file after you marked it
-- as read, the signature changes and the file counts as unread again.
function M.signature(worktree, path)
  if not worktree then return "commit" end
  local st = uv.fs_stat(worktree .. "/" .. path)
  if not st then return "gone" end
  return st.size .. ":" .. st.mtime.sec .. "." .. st.mtime.nsec
end

local read_cache = {}
function M.read_state(branch, cwd)
  local p = read_path(branch, cwd)
  if not p then return {} end
  local s = read(p)
  local ok, data = pcall(vim.json.decode, s or "{}")
  read_cache[p] = ok and type(data) == "table" and data or {}
  return read_cache[p]
end

-- true if the file is marked as read and has not changed since.
function M.is_read(state, worktree, path)
  local sig = state[path]
  return sig ~= nil and (sig == "commit" or sig == M.signature(worktree, path))
end

function M.set_read(branch, worktree, path, on, cwd)
  local state = M.read_state(branch, cwd)
  state[path] = on and M.signature(worktree, path) or nil
  write(read_path(branch, cwd), vim.json.encode(state))
  return state
end

-- Open notes ("- [ ]") and resolved notes ("- [x]") in the notes file.
function M.notes(branch, cwd)
  local p = M.notes_path(branch, cwd)
  local s = p and read(p)
  local list, open = {}, 0
  if not s then return list, 0 end
  local cur
  for line in (s .. "\n"):gmatch("([^\n]*)\n") do
    local mark, loc, text = line:match("^%- %[([ xX])%] `([^`]+)`[^:]*:%s*(.*)$")
    if mark then
      local path, l1, l2 = loc:match("^(.-):(%d+)%-?(%d*)$")
      cur = {
        done = mark ~= " ",
        path = path or loc,
        line = tonumber(l1),
        line2 = tonumber(l2 ~= "" and l2 or l1),
        old = line:find("(old code", 1, true) ~= nil,
        text = text,
      }
      table.insert(list, cur)
      if not cur.done then open = open + 1 end
    end
  end
  return list, open
end

-- Notes were sent (or copied) for Lane. Also keep the branch head at that
-- moment, so the next review can show only what changed since ("since your review").
function M.mark_sent(branch, cwd)
  local d = M.reviews_dir(cwd)
  if not d then return end
  write(d .. "/" .. safe(branch) .. ".sent", tostring(os.time()))
  local sha = M.git(cwd or vim.fn.getcwd(), { "rev-parse", "--verify", "--quiet", "refs/heads/" .. branch })
  if sha and sha ~= "" then write(d .. "/" .. safe(branch) .. ".sent_sha", sha) end
end

-- Branch head when the notes were last sent, if that commit still exists.
function M.sent_sha(branch, cwd)
  local d = M.reviews_dir(cwd)
  local sha = d and read(d .. "/" .. safe(branch) .. ".sent_sha")
  sha = sha and vim.trim(sha)
  if not sha or sha == "" then return nil end
  return M.git(cwd or vim.fn.getcwd(), { "rev-parse", "--verify", "--quiet", sha .. "^{commit}" }) and sha or nil
end

function M.sent_time(branch, cwd)
  local d = M.reviews_dir(cwd)
  return tonumber(d and read(d .. "/" .. safe(branch) .. ".sent") or "")
end

-- Branch that a PR for this task targets: base_ref when it is a branch name,
-- else the integration branch from .lane/lane.config, else "dev".
function M.pr_base(worktree)
  local info = M.task_info(worktree)
  local b = info and info.base_ref
  if b and b ~= "" and not (#b >= 7 and b:match("^%x+$")) then return (b:gsub("^origin/", "")) end
  local common = M.git(worktree, { "rev-parse", "--path-format=absolute", "--git-common-dir" })
  local cfg = common and M.read_file(vim.fn.fnamemodify(common, ":h") .. "/.lane/lane.config") or ""
  return cfg:match('integration_branch"?%s*[:=]%s*"([^"]+)"') or "dev"
end

-- ---------------------------------------------------------------------------
-- File groups and risk
-- ---------------------------------------------------------------------------

M.GROUPS = { "Code", "Tests", "Config", "Docs & Lane" }

function M.group_of(path)
  local name = path:match("[^/]+$") or path
  if path:match("^docs/") or path:match("^%.lane/") or path:match("^%.claude/") or name:match("%.md$") then
    return "Docs & Lane"
  end
  if path:match("^tests?/") or path:match("/tests?/") or path:match("__tests__/")
    or name:match("%.test%.") or name:match("%.spec%.") or name:match("^test_.*%.py$")
    or name:match("_test%.py$") or name == "conftest.py" then
    return "Tests"
  end
  if name:match("^package") or name:match("lock") or name:match("^tsconfig") or name:match("%.config%.")
    or name:match("^%.") or path:match("^%.github/") or name:match("%.ya?ml$") or name:match("%.toml$")
    or name:match("%.ini$") or name:match("%.cfg$") or name:match("^Dockerfile") or name == "Makefile" then
    return "Config"
  end
  return "Code"
end

local SENSITIVE = { "auth", "security", "permission", "migration", "payment", "secret", "token", "jwt" }

-- 1 (low) to 3 (high): size of the change, plus sensitive paths.
function M.risk(file)
  local s = file.stats or {}
  local n = (s.additions or 0) + (s.deletions or 0)
  local r = n < 30 and 1 or n < 150 and 2 or 3
  local lower = file.path:lower()
  for _, w in ipairs(SENSITIVE) do
    if lower:find(w, 1, true) then r = r + 1 break end
  end
  return math.min(r, 3)
end

-- ---------------------------------------------------------------------------
-- Repos and tasks (Inbox, toast)
-- ---------------------------------------------------------------------------

-- Repos with Lane: the current repo and its sibling folders that have .lane/.
function M.repos()
  local top = M.git(vim.fn.getcwd(), { "rev-parse", "--path-format=absolute", "--git-common-dir" })
  local root = top and vim.fn.fnamemodify(top, ":h") or vim.fn.getcwd()
  local parent = vim.fn.fnamemodify(root, ":h")
  local out, seen = {}, {}
  local function add(r)
    if not seen[r] and vim.fn.isdirectory(r .. "/.lane") == 1 and vim.fn.isdirectory(r .. "/.git") == 1 then
      seen[r] = true
      table.insert(out, r)
    end
  end
  add(root)
  for _, d in ipairs(vim.fn.glob(parent .. "/*", false, true)) do add(d) end
  return out
end

-- Worktrees with a branch: { path, branch } (the main checkout is skipped).
function M.worktrees(repo)
  local out = {}
  local s = M.git(repo, { "worktree", "list", "--porcelain" }) or ""
  local path
  for line in (s .. "\n"):gmatch("([^\n]*)\n") do
    if line:match("^worktree ") then path = line:sub(10) end
    local b = line:match("^branch refs/heads/(.+)$")
    if b and path ~= repo then table.insert(out, { path = path, branch = b }) end
  end
  return out
end

return M
