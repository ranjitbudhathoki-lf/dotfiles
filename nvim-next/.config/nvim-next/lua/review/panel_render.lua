-- Calm review file list. Loaded from plugins/diffview.lua in place of
-- Diffview's "diffview.scene.views.diff.render". Based on diffview.nvim
-- commit 4516612 (June 2024).
--
--    Client Interview API                               task title
--    dev ← T-client-interviews · 4 commits
--    ━━━━━━━━━━━━──────────── 6/16 · ✎ 2               files read
--    ✓ 2242 tests · 3 critic flags
--    ◆ since your review · unread only      (only when a mode is on)
--    ⌕ Filter files…                         f
--
--    CODE                                   5/12        group (fold with <CR>)
--     app/routers                                       folder that holds files
--   ▎ interviews.py                      +80 −3         ▎ = risk (yellow, red)
--     ✓ jobs.py                             +4          ✓ = read (x)
--    Commits ●─●─◉─○ 3/4                                timeline
--
-- Only the text inside each line changed, so clicks and <CR> still work.
local config = require("diffview.config")
local hl = require("diffview.hl")
local lane = require("review.lane")

local W = 45 -- panel width, set on each render
local sw = vim.fn.strdisplaywidth
local R -- review context for this render: { lane, read, worktree }

-- "src/features/candidates/hooks" -> "…/candidates/hooks" when it does not fit.
local function short_path(p, n)
  if sw(p) <= n then return p end
  return "…" .. vim.fn.strcharpart(p, vim.fn.strchars(p) - (n - 1))
end

local function is_read(file)
  return R and R.read and lane.is_read(R.read, R.worktree, file.path)
end

---@param comp  RenderComponent
---@param show_path boolean
local function render_file(comp, show_path)
  ---@type FileEntry
  local file = comp.context
  local done = is_read(file)

  -- Risk stripe: yellow = medium, red = high. Low risk has no stripe.
  -- Code and Config only: almost every test file is long, so a stripe there says little.
  local g = R and lane.group_of(file.path)
  local risk = (g == "Code" or g == "Config") and lane.risk(file) or 0
  comp:add_text(risk >= 2 and "▎" or " ", risk >= 2 and ("ReviewRisk" .. risk) or nil)
  comp:add_text(" ")
  local used = 2
  if done then
    comp:add_text("✓ ", "ReviewReadMark")
    used = used + 2
  end

  -- "+13 −1", only the parts that are not zero.
  local stats = {}
  if file.stats and file.stats.additions then
    if file.stats.additions > 0 then table.insert(stats, "+" .. file.stats.additions) end
    if (file.stats.deletions or 0) > 0 then table.insert(stats, "−" .. file.stats.deletions) end
  elseif file.stats and file.stats.conflicts then
    local n = file.stats.conflicts
    table.insert(stats, n > 0 and tostring(n) or config.get_config().signs.done)
  end
  if file.kind == "conflicting" and not (file.stats and file.stats.conflicts) then table.insert(stats, "!") end
  local stat_text = table.concat(stats, " ")
  -- Open review notes on this file: "✎2".
  local nnotes = R and R.notes and R.notes[file.path] or 0
  local note_text = nnotes > 0 and ("✎" .. nnotes .. " ") or ""
  used = used + sw(note_text)

  local path = show_path and (" " .. file.parent_path) or ""
  local room = W - used - sw(stat_text) - 2
  local name = file.basename
  if sw(name) > room then
    name = vim.fn.strcharpart(name, 0, math.max(room - 1, 1)) .. "…"
    path = ""
  elseif sw(name) + sw(path) > room then
    path = vim.fn.strcharpart(path, 0, math.max(room - sw(name) - 1, 0)) .. (room - sw(name) > 1 and "…" or "")
  end
  -- The name color gives the status: yellow = modified, green = added, red = deleted.
  local name_hl = file.active and "DiffviewFilePanelSelected"
    or done and "ReviewReadName"
    or ("DiffviewFileName" .. (file.status == "?" and "Untracked" or file.status or ""))
  comp:add_text(name, name_hl)
  used = used + sw(name)
  if path ~= "" then
    comp:add_text(path, "DiffviewFilePanelPath")
    used = used + sw(path)
  end
  comp:add_text(string.rep(" ", math.max(W - used - sw(stat_text) - 1, 1)))
  if note_text ~= "" then comp:add_text(note_text, "ReviewNoteCount") end
  comp:add_text(stat_text, done and "ReviewReadName" or "ReviewStats")
  comp:ln()
end

---@param comp RenderComponent
local function render_file_list(comp)
  for _, file_comp in ipairs(comp.components) do
    render_file(file_comp, true)
  end
end

---@param depth integer
---@param comp RenderComponent
local function render_file_tree_recurse(depth, comp)
  local conf = config.get_config()

  if comp.name == "file" then
    render_file(comp, false)
    return
  end

  if comp.name ~= "directory" then return end

  local dir = comp.components[1]
  local items = comp.components[2]
  local ctx = comp.context --[[@as DirData ]]

  -- Group row: "CODE ............ 5/12". A blank line above every group but the first.
  if ctx.group then
    local total, nread = #ctx.files, 0
    for _, f in ipairs(ctx.files) do if is_read(f) then nread = nread + 1 end end
    local label = (ctx.collapsed and "▸ " or "▾ ") .. ctx.name:upper()
    local count = R and (nread .. "/" .. total) or tostring(total)
    if R and nread == total then count = "✓ " .. count end
    if not ctx.first then dir:ln() end
    dir:add_text(" " .. label, "ReviewGroup")
    dir:add_text(string.rep(" ", math.max(W - 2 - sw(label) - sw(count), 1)))
    dir:add_text(count, (R and nread == total) and "ReviewGroupDone" or "ReviewGroupCount")
    dir:ln()
    if not ctx.collapsed then
      for _, item in ipairs(items.components) do render_file_tree_recurse(depth, item) end
    end
    return
  end

  -- Folder row (Calm review): the full path of a folder that holds files.
  if ctx.flat then
    local label = ctx.path == "." and "(top folder)" or ctx.path
    dir:add_text("  " .. (ctx.collapsed and "▸ " or "") .. short_path(label, W - 4), "ReviewDir")
    dir:ln()
    if not ctx.collapsed then
      for _, item in ipairs(items.components) do render_file_tree_recurse(depth, item) end
    end
    return
  end

  -- Conflicts and staged files keep the normal folder tree.
  dir:add_text(" " .. string.rep("  ", depth))
  dir:add_text(ctx.collapsed and conf.signs.fold_closed or conf.signs.fold_open, "DiffviewNonText")
  dir:add_text(" " .. ctx.name, "DiffviewFolderName")
  dir:ln()
  if not ctx.collapsed then
    for _, item in ipairs(items.components) do render_file_tree_recurse(depth + 1, item) end
  end
end

---@param comp RenderComponent
local function render_file_tree(comp)
  for _, c in ipairs(comp.components) do
    render_file_tree_recurse(0, c)
  end
end

---@param listing_style "list"|"tree"
---@param comp RenderComponent
local function render_files(listing_style, comp)
  if listing_style == "list" then
    return render_file_list(comp)
  end
  render_file_tree(comp)
end

-- One line: left pieces, then right pieces at the right edge.
local function line_lr(comp, left, right)
  local used = 0
  for _, p in ipairs(left) do comp:add_text(p[1], p[2]); used = used + sw(p[1]) end
  local rw = 0
  for _, p in ipairs(right or {}) do rw = rw + sw(p[1]) end
  if right then comp:add_text(string.rep(" ", math.max(W - used - rw - 1, 1))) end
  for _, p in ipairs(right or {}) do comp:add_text(p[1], p[2]) end
  comp:ln()
end

local function short(s, n)
  if sw(s) <= n then return s end
  return vim.fn.strcharpart(s, 0, math.max(n - 1, 1)) .. "…"
end

---@param panel FilePanel
return function(panel)
  if not panel.render_data then
    return
  end

  panel.render_data:clear()
  local width = panel:infer_width()
  W = width

  -- The review this panel belongs to (set by open_diff in plugins/diffview.lua).
  R = nil
  for _, v in ipairs(require("diffview.lib").views) do
    if v.panel == panel and v.lane then
      R = { lane = v.lane, worktree = v.lane.path, read = lane.read_state(v.lane.branch, v.lane.path or v.lane.repo), notes = {} }
      for _, n in ipairs((lane.notes(v.lane.branch, v.lane.path or v.lane.repo))) do
        if not n.done then R.notes[n.path] = (R.notes[n.path] or 0) + 1 end
      end
    end
  end

  local filter, code_only = nil, false
  for _, a in ipairs(panel.path_args or {}) do
    if a:find(":(exclude)", 1, true) then code_only = true end
    filter = filter or a:match("^:%(glob,icase%)%*%*/%*(.-)%*$")
  end

  local comp = panel.components.path.comp

  -- Task header.
  local L = R and R.lane
  local title = (L and L.title) or vim.fn.fnamemodify(panel.adapter.ctx.toplevel, ":t")
  comp:add_line()
  line_lr(comp, { { " " .. short(title, width - 3), "ReviewTaskTitle" } })

  if L then
    local ncommits = L.commits and #L.commits or 0
    local base = L.base_label or L.base
    local tail = " · " .. ncommits .. " commits"
    local branch = short(L.branch, width - sw(base) - sw(tail) - 5)
    line_lr(comp, {
      { " " .. base, "ReviewBaseRef" }, { " ← ", "DiffviewFilePanelPath" }, { branch, "ReviewBranchRef" },
      { tail, "DiffviewFilePanelPath" },
    })

    -- Progress: files read (Docs & Lane files do not count). The same count as
    -- the groups below, and as the statusline when the list is closed.
    local total, nread = 0, 0
    for _, f in ipairs(panel.files.working) do
      if lane.group_of(f.path) ~= "Docs & Lane" then
        total = total + 1
        if is_read(f) then nread = nread + 1 end
      end
    end
    local _, open_notes = lane.notes(L.branch, L.path or L.repo)
    local count = nread .. "/" .. total
    local notes = open_notes > 0 and (" · ✎ " .. open_notes) or ""
    local bar_w = math.max(width - 4 - sw(count) - sw(notes), 6)
    local filled = total > 0 and math.floor(bar_w * nread / total + 0.5) or 0
    local pieces = {
      { " " },
      { string.rep("━", filled), "ReviewProgress" },
      { string.rep("━", bar_w - filled), "ReviewProgressBg" },
      { " " .. count, (total > 0 and nread == total) and "ReviewGroupDone" or "DiffviewFilePanelPath" },
    }
    if notes ~= "" then table.insert(pieces, { notes, "ReviewNoteCount" }) end
    line_lr(comp, pieces)

    if L.tests or (L.flags or 0) > 0 then
      local t = {}
      if L.tests then
        if (L.tests.failed or 0) > 0 then
          table.insert(t, { " ✗ " .. L.tests.failed .. " tests failed", "ReviewTestsBad" })
        else
          table.insert(t, { " ✓ " .. (L.tests.passed or "?") .. " tests", "ReviewTestsOk" })
        end
      end
      if (L.flags or 0) > 0 then table.insert(t, { " · " .. L.flags .. " critic flags", "DiffviewFilePanelPath" }) end
      line_lr(comp, t)
    end
  end

  -- Active view modes: "◆ since your review · unread only · spaces hidden".
  if L then
    local modes = {}
    if L.since then table.insert(modes, "since your review") end
    if L.unread_only then table.insert(modes, "unread only") end
    if vim.g.review_iwhite then table.insert(modes, "spaces hidden") end
    if #modes > 0 then line_lr(comp, { { " ◆ " .. table.concat(modes, " · "), "ReviewModeLine" } }) end
  end

  -- Filter box. Press f (or <CR> on this line) to type a filter, F to clear it.
  comp:add_line()
  local box_w = width - 2
  local label = filter and ("⌕ " .. filter) or "⌕ Filter files"
  local hint = filter and "F clear" or "f"
  local pad = math.max(box_w - 2 - sw(label) - sw(hint), 1)
  comp:add_text(" ")
  comp:add_text(" " .. label, filter and "ReviewFilterText" or "ReviewFilterBox")
  comp:add_text(string.rep(" ", pad), "ReviewFilterBox")
  comp:add_text(hint .. " ", "ReviewFilterBox")
  comp:ln()
  comp:add_line()

  if #panel.files.conflicting > 0 then
    comp = panel.components.conflicting.title.comp
    comp:add_text(" ▾ Conflicts ", "DiffviewFilePanelTitle")
    comp:add_text(" " .. #panel.files.conflicting .. " ", "DiffviewFilePanelCounter")
    comp:ln()

    render_files(panel.listing_style, panel.components.conflicting.files.comp)
    panel.components.conflicting.margin.comp:add_line()
  end

  local has_other_files = #panel.files.conflicting > 0 or #panel.files.staged > 0

  if #panel.files.working > 0 or not has_other_files then
    -- In tree style the groups are the titles; the list style keeps "Changes".
    if panel.listing_style == "list" or #panel.files.working == 0 then
      comp = panel.components.working.title.comp
      comp:add_text(" ▾ Changes ", "DiffviewFilePanelTitle")
      comp:add_text(" " .. #panel.files.working .. " ", "DiffviewFilePanelCounter")
      comp:ln()
    end

    render_files(panel.listing_style, panel.components.working.files.comp)
    panel.components.working.margin.comp:add_line()
  end

  if #panel.files.staged > 0 then
    comp = panel.components.staged.title.comp
    comp:add_text(" ▾ Staged changes ", "DiffviewFilePanelTitle")
    comp:add_text(" " .. #panel.files.staged .. " ", "DiffviewFilePanelCounter")
    comp:ln()

    render_files(panel.listing_style, panel.components.staged.files.comp)
    panel.components.staged.margin.comp:add_line()
  end

  -- Footer: commit timeline, then the code-only state.
  comp = panel.components.info.title.comp
  if L and L.commits and #L.commits > 0 then
    local n, cur = #L.commits, L.commit
    local pieces = { { " Commits ", "ReviewGroup" } }
    local max_dots = math.min(n, math.max(math.floor((width - 20) / 2), 4))
    local first = 1
    if cur and n > max_dots then first = math.max(1, math.min(cur - 5, n - max_dots + 1)) end
    for i = first, first + max_dots - 1 do
      local seen = cur == nil or i < cur
      table.insert(pieces, { i == cur and "◉" or seen and "●" or "○", i == cur and "ReviewDotCur" or seen and "ReviewDotSeen" or "ReviewDot" })
      if i < first + max_dots - 1 then table.insert(pieces, { "─", "ReviewDotLine" }) end
    end
    if n > max_dots then table.insert(pieces, { " +" .. (n - max_dots), "ReviewHint" }) end
    table.insert(pieces, { cur and ("  " .. cur .. "/" .. n) or ("  all " .. n), "DiffviewFilePanelPath" })
    line_lr(comp, pieces)
    if cur then
      line_lr(comp, { { " " .. short(L.commits[cur].subject, width - 2), "DiffviewFilePanelPath" } })
    end
    comp:add_line(" ] next  [ prev  A all commits", "ReviewHint")
  end
  if L then comp:add_line(" u unread  s since review  w spaces", "ReviewHint") end
  comp:add_line(code_only and " docs hidden · <leader>rf show" or " all files · <leader>rf code only", "ReviewHint")
  if L and L.unread_only and #panel.files.working > 0 then
    local left = false
    for _, f in ipairs(panel.files.working) do if not is_read(f) then left = true break end end
    if not left then
      comp = panel.components.working.title.comp
      comp:add_line(" ✓ Every file is read. Press u to see all.", "ReviewGroupDone")
    end
  end
end
