-- File groups in the Diffview file list (tree style): Code, Tests, Config,
-- Docs & Lane. Each group is a row that you can fold with <CR> or za.
-- "Docs & Lane" starts folded. Inside a group, each folder that holds files is
-- one row with its full path (src/app/router), not one row per folder level.
--
-- This replaces FilePanel:update_components and FilePanel:ordered_file_list of
-- diffview.nvim (commit 4516612). Only the "working" (Changes) part is new;
-- the rest is the same as the original.
local lane = require("review.lane")

local M = {}

function M.setup()
  local FilePanel = require("diffview.scene.views.diff.file_panel").FilePanel
  local renderer = require("diffview.renderer")
  local utils = require("diffview.utils")
  if FilePanel._review_groups then return end
  FilePanel._review_groups = true

  local orig_update, orig_ordered = FilePanel.update_components, FilePanel.ordered_file_list

  function FilePanel:update_components()
    if self.listing_style ~= "tree" then return orig_update(self) end

    self.files.conflicting_tree:update_statuses()
    self.files.staged_tree:update_statuses()
    local flatten = { flatten_dirs = self.tree_options.flatten_dirs }

    -- Unread only (u): files marked as read are left out.
    local L
    for _, v in ipairs(require("diffview.lib").views) do
      if v.panel == self then L = v.lane end
    end
    local read = L and L.unread_only and lane.read_state(L.branch, L.path or L.repo)

    local buckets = {}
    for _, f in ipairs(self.files.working) do
      if read and lane.is_read(read, L.path, f.path) then goto continue end
      local g = lane.group_of(f.path)
      buckets[g] = buckets[g] or {}
      table.insert(buckets[g], f)
      ::continue::
    end

    -- Each group: one row per folder that holds files (full path, in path order),
    -- with its files right below it. Folders keep their folded state across refreshes.
    self._group_ctx = self._group_ctx or {}
    self._dir_ctx = self._dir_ctx or {}
    self._flat = {}
    local working_files = { name = "files" }
    local first = true
    for _, g in ipairs(lane.GROUPS) do
      local files = buckets[g]
      if files then
        local by_dir, dirs = {}, {}
        for _, f in ipairs(files) do
          local d = f.parent_path
          if not d or d == "" then d = "." end
          if not by_dir[d] then by_dir[d] = {}; table.insert(dirs, d) end
          table.insert(by_dir[d], f)
        end
        table.sort(dirs)
        local items, order = { name = "items" }, {}
        for _, d in ipairs(dirs) do
          table.sort(by_dir[d], function(a, b) return a.basename < b.basename end)
          local key = g .. "\0" .. d
          local dctx = self._dir_ctx[key] or { name = d, path = d, kind = "working", status = " ", collapsed = false, flat = true }
          self._dir_ctx[key] = dctx
          local sub = { name = "items" }
          for _, f in ipairs(by_dir[d]) do
            sub[#sub + 1] = { name = "file", context = f }
            table.insert(order, f)
          end
          items[#items + 1] = { name = "directory", context = dctx, { name = "dir_name" }, sub }
        end
        self._flat[g] = order
        local ctx = self._group_ctx[g]
          or { name = g, path = "\0group/" .. g, kind = "working", status = " ", group = true, collapsed = g == "Docs & Lane" }
        ctx.files = files
        ctx.first = first
        first = false
        self._group_ctx[g] = ctx
        working_files[#working_files + 1] = { name = "directory", context = ctx, { name = "dir_name" }, items }
      end
    end

    local conflicting_files = utils.tbl_merge({ name = "files" }, self.files.conflicting_tree:create_comp_schema(flatten))
    local staged_files = utils.tbl_merge({ name = "files" }, self.files.staged_tree:create_comp_schema(flatten))

    self.components = self.render_data:create_component({
      { name = "path" },
      { name = "conflicting", { name = "title" }, conflicting_files, { name = "margin" } },
      { name = "working", { name = "title" }, working_files, { name = "margin" } },
      { name = "staged", { name = "title" }, staged_files, { name = "margin" } },
      { name = "info", { name = "title" }, { name = "entries" } },
    })

    self.constrain_cursor = renderer.create_cursor_constraint({
      self.components.conflicting.files.comp,
      self.components.working.files.comp,
      self.components.staged.files.comp,
    })
  end

  -- Next/previous file (<Tab>, <S-Tab>) follows the group order.
  function FilePanel:ordered_file_list()
    if self.listing_style ~= "tree" or not self._flat then return orig_ordered(self) end
    local out = vim.tbl_map(function(n) return n.data end, self.files.conflicting_tree.root:leaves())
    for _, g in ipairs(lane.GROUPS) do
      vim.list_extend(out, self._flat[g] or {})
    end
    vim.list_extend(out, vim.tbl_map(function(n) return n.data end, self.files.staged_tree.root:leaves()))
    return out
  end
end

return M
