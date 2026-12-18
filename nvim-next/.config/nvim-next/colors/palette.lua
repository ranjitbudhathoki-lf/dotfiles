-- One colorscheme for every theme. Colors: the current theme file (lua/next/theme.lua).
-- Highlight groups: lua/next/highlights.lua.
local theme = require("next.theme")
local t = theme.get()
theme.applied = t
require("next.highlights").apply(t)
