-- Custom highlight groups for this config: review, Lane Inbox, explorer, popups.
-- All colors come from the current theme (lua/ui/theme.lua). The palette (c) uses
-- Catppuccin's color names for every theme, so this file works with all of them.
-- Used by lua/ui/theme.lua (after each colorscheme load) and plugins/ui-ide.lua.
local M = {}

local function blend(fg, bg, a) return require("ui.theme").blend(fg, bg, a) end

-- Shared names for the colors this config uses.
function M.palette(c)
  c = c or require("ui.theme").palette()
  return {
    c = c,
    editor = c.base, chrome = c.mantle, border = c.surface0, fg = c.text, dim = c.overlay1,
    faint = c.surface2, accent = c.blue, select = c.surface0, guide = c.surface1,
    -- git status
    added = c.green, untracked = c.teal, modified = c.yellow, deleted = c.red, conflict = c.maroon,
    -- diff
    add_line = blend(c.green, c.base, 0.12), add_word = blend(c.green, c.base, 0.32), add_bar = c.green,
    del_line = blend(c.red, c.base, 0.12), del_word = blend(c.red, c.base, 0.32), del_bar = c.red,
    filler = c.mantle,
  }
end

function M.groups(c)
  local P = M.palette(c)
  local float = c.mantle
  local g = {
    -- Window chrome.
    WinSeparator = { fg = P.border },
    FloatBorder = { fg = c.surface2, bg = float },
    NormalFloat = { fg = P.fg, bg = float },
    FloatTitle = { fg = c.crust, bg = c.blue, bold = true },
    CursorLineNr = { fg = c.lavender, bold = true },
    Folded = { fg = P.dim, bg = c.mantle, italic = true },

    -- :diffthis and git previews outside Diffview.
    DiffAdd = { bg = P.add_line },
    DiffDelete = { fg = P.filler, bg = P.filler },
    DiffChange = { bg = blend(c.blue, c.base, 0.08) },
    DiffText = { bg = blend(c.blue, c.base, 0.26) },

    -- Diffview diff windows (mapped per side in plugins/diffview.lua).
    ReviewAddLine = { bg = P.add_line },
    ReviewAddWord = { bg = P.add_word },
    ReviewDelLine = { bg = P.del_line },
    ReviewDelWord = { bg = P.del_word },
    ReviewFiller = { fg = P.filler, bg = P.filler },
    ReviewBarAdd = { fg = P.add_bar },
    ReviewBarDel = { fg = P.del_bar },
    ReviewFold = { fg = P.dim, bg = c.mantle, italic = true },
    ReviewOldPill = { fg = c.red, bold = true },
    ReviewNewPill = { fg = c.green, bold = true },
    ReviewWinbarRef = { fg = P.fg, bold = true },
    ReviewWinbar = { fg = P.dim },
    ReviewHud = { fg = P.dim },
    ReviewFilterBox = { fg = P.dim, bg = c.surface0 },
    ReviewFilterText = { fg = P.fg, bg = c.surface0, bold = true },

    -- Review file list ("Calm review").
    ReviewTaskTitle = { fg = P.fg, bold = true },
    ReviewBaseRef = { fg = c.mauve },
    ReviewBranchRef = { fg = c.sapphire },
    ReviewProgress = { fg = c.blue },
    ReviewProgressBg = { fg = c.surface0 },
    ReviewNoteCount = { fg = c.mauve, bold = true },
    ReviewModeLine = { fg = c.peach, italic = true },
    -- Bottom panel (lua/ui/panel.lua)
    PanelNormal = { fg = c.text, bg = c.mantle },
    PanelBar = { fg = c.overlay1, bg = c.mantle },
    PanelTab = { fg = c.overlay1, bg = c.mantle },
    PanelTabActive = { fg = c.text, bg = c.mantle, bold = true, underline = true, sp = c.blue },
    PanelHint = { fg = c.overlay0, bg = c.mantle },
    -- Command center pill in the tab bar
    CommandCenter = { fg = c.subtext0, bg = c.surface0 },
    CommandCenterIcon = { fg = c.blue, bg = c.surface0 },
    ReviewTestsOk = { fg = c.green },
    ReviewTestsBad = { fg = c.red, bold = true },
    ReviewGroup = { fg = c.subtext0, bold = true },
    ReviewGroupCount = { fg = P.dim },
    ReviewGroupDone = { fg = c.green, bold = true },
    ReviewDir = { fg = P.dim },
    ReviewStats = { fg = P.dim },
    ReviewReadName = { fg = c.surface2 },
    ReviewReadMark = { fg = c.green },
    ReviewRisk2 = { fg = c.yellow },
    ReviewRisk3 = { fg = c.red },
    ReviewDot = { fg = c.surface2 },
    ReviewDotSeen = { fg = c.blue },
    ReviewDotCur = { fg = c.text, bold = true },
    ReviewDotLine = { fg = c.surface1 },
    ReviewHint = { fg = c.overlay0 },
    ReviewNoteIcon = { fg = c.crust, bg = c.mauve, bold = true },
    ReviewNoteText = { fg = c.mauve, bg = blend(c.mauve, c.base, 0.12), italic = true },
    ReviewNoteDoneIcon = { fg = c.green, bg = blend(c.green, c.base, 0.12) },
    ReviewNoteDone = { fg = P.dim, bg = c.mantle, strikethrough = true },
    ReviewBuddyNormal = { fg = P.fg, bg = float },
    ReviewBuddyBorder = { fg = c.mauve, bg = float },
    ReviewBuddyTitle = { fg = c.crust, bg = c.mauve, bold = true },

    -- Lane Inbox.
    InboxTitle = { fg = P.fg, bold = true },
    InboxDim = { fg = P.dim },
    InboxRepo = { fg = c.subtext0, bold = true },
    InboxRepoName = { fg = c.blue },
    InboxTaskTitle = { fg = P.fg, bold = true },
    InboxOk = { fg = c.green },
    InboxBad = { fg = c.red, bold = true },
    InboxChipNew = { fg = c.yellow, bg = blend(c.yellow, c.base, 0.14), bold = true },
    InboxChipAnswered = { fg = c.crust, bg = c.yellow, bold = true },
    InboxChipProgress = { fg = c.blue, bg = blend(c.blue, c.base, 0.14), bold = true },
    InboxChipNotes = { fg = c.mauve, bg = blend(c.mauve, c.base, 0.14), bold = true },
    InboxChipReady = { fg = c.green, bg = blend(c.green, c.base, 0.14), bold = true },
    InboxChipWorking = { fg = c.subtext0, bg = c.surface0, bold = true },
    InboxChipStale = { fg = P.dim, bg = c.mantle, bold = true },

    -- Explorer and pickers (Snacks).
    SnacksPickerTree = { fg = P.guide },
    SnacksPickerDirectory = { fg = P.fg },
    SnacksPickerPathHidden = { fg = P.dim },
    SnacksPickerPathIgnored = { fg = c.surface2 },
    SnacksPickerGitStatusModified = { fg = P.modified },
    SnacksPickerGitStatusAdded = { fg = P.added },
    SnacksPickerGitStatusUntracked = { fg = P.untracked },
    SnacksPickerGitStatusDeleted = { fg = P.deleted },
    SnacksPickerGitStatusRenamed = { fg = P.untracked },
    SnacksPickerGitStatusIgnored = { fg = c.surface2 },
    SnacksPickerListCursorLine = { bg = c.surface0 },
    SnacksPickerMatch = { fg = c.blue, bold = true },
    SnacksPickerTitle = { fg = c.crust, bg = c.blue, bold = true },

    -- Completion menu.
    BlinkCmpMenu = { fg = P.fg, bg = float },
    BlinkCmpMenuBorder = { fg = c.surface2, bg = float },
    BlinkCmpMenuSelection = { bg = c.surface0, bold = true },
    BlinkCmpLabelMatch = { fg = c.blue, bold = true },
    BlinkCmpDoc = { fg = P.fg, bg = float },
    BlinkCmpDocBorder = { fg = c.surface2, bg = float },
    BlinkCmpSignatureHelpBorder = { fg = c.surface2, bg = float },

    -- Inlay hints (parameter names, types) and reference counts: dim, so code stays first.
    LspInlayHint = { fg = c.overlay0, bg = blend(c.surface0, c.base, 0.5), italic = true },
    LspCodeLens = { fg = c.overlay0, italic = true },
    LspCodeLensSeparator = { fg = c.surface2 },
    -- Error count at the right of the tab bar.
    TabErrors = { fg = c.red, bg = c.mantle },
    TabWarnings = { fg = c.yellow, bg = c.mantle },

    -- Unused imports and variables: faded, like VS Code (LSP "unnecessary" tag).
    DiagnosticUnnecessary = { fg = c.overlay0, undercurl = false, underline = false },
    -- Cursor color by mode (see guicursor in config/options.lua).
    CursorNormal = { fg = c.base, bg = c.rosewater },
    CursorInsert = { fg = c.base, bg = c.green },
    CursorVisual = { fg = c.base, bg = c.mauve },
    CursorReplace = { fg = c.base, bg = c.red },
    BlinkCmpSource = { fg = c.overlay0, italic = true },

    -- Start screen.
    DashTitle = { fg = c.text, bold = true },
    DashBranch = { fg = c.mauve },
    DashChanged = { fg = c.peach },
    DashClean = { fg = c.green },
    DashDim = { fg = c.overlay1 },
    SnacksDashboardIcon = { fg = c.blue },
    SnacksDashboardKey = { fg = c.mauve, bold = true },
    SnacksDashboardDesc = { fg = c.subtext1 },
    SnacksDashboardTitle = { fg = c.subtext0, bold = true },
    SnacksDashboardFooter = { fg = c.overlay0, italic = true },
    SnacksDashboardSpecial = { fg = c.overlay1 },
    SnacksDashboardFile = { fg = c.text },
    SnacksDashboardDir = { fg = c.overlay0 },

    -- Sticky scroll.
    TreesitterContext = { bg = c.mantle },
    TreesitterContextBottom = { sp = c.surface1, underline = true },
    TreesitterContextLineNumber = { fg = c.overlay0, bg = c.mantle },

    -- Diffview file list: a sidebar in the mantle color.
    DiffviewNormal = { fg = P.fg, bg = P.chrome },
    DiffviewEndOfBuffer = { fg = P.chrome, bg = P.chrome },
    DiffviewSignColumn = { bg = P.chrome },
    DiffviewCursorLine = { bg = c.surface0 },
    DiffviewWinSeparator = { fg = P.border, bg = P.chrome },
    DiffviewFilePanelTitle = { fg = P.fg, bold = true },
    DiffviewFilePanelCounter = { fg = P.dim },
    DiffviewFilePanelRootPath = { fg = P.fg },
    DiffviewFilePanelPath = { fg = P.dim },
    DiffviewFilePanelFileName = { fg = P.fg },
    DiffviewFilePanelSelected = { fg = c.text, bold = true },
    DiffviewFilePanelInsertions = { fg = c.green },
    DiffviewFilePanelDeletions = { fg = c.red },
    DiffviewFilePanelConflicts = { fg = P.conflict },
    DiffviewFolderSign = { fg = c.blue },
    DiffviewFolderName = { fg = P.fg },
    DiffviewNonText = { fg = P.dim },
    DiffviewIndentGuide = { fg = P.guide },
    DiffviewStatusAdded = { fg = P.added, bold = true },
    DiffviewStatusUntracked = { fg = P.untracked, bold = true },
    DiffviewStatusModified = { fg = P.modified, bold = true },
    DiffviewStatusRenamed = { fg = P.untracked, bold = true },
    DiffviewStatusCopied = { fg = P.untracked, bold = true },
    DiffviewStatusTypeChange = { fg = P.modified, bold = true },
    DiffviewStatusDeleted = { fg = P.deleted, bold = true },
    DiffviewStatusUnmerged = { fg = P.conflict, bold = true },
    DiffviewStatusBroken = { fg = P.deleted, bold = true },
    DiffviewStatusUnknown = { fg = P.dim },
  }
  -- File names colored by git status. "?" (untracked) is not allowed in a group name.
  local status = {
    A = P.added, ["?"] = P.untracked, M = P.modified, D = P.deleted,
    R = P.untracked, C = P.untracked, T = P.modified, U = P.conflict, X = P.deleted, B = P.deleted,
  }
  for letter, color in pairs(status) do
    g["DiffviewFileName" .. (letter == "?" and "Untracked" or letter)] = { fg = color, strikethrough = letter == "D" or nil }
  end
  return g
end

return M
