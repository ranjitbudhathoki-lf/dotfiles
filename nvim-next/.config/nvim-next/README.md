# nvim-next

A small Neovim for the "next UI" setup.
It does one job: read and edit code, and review Lane tasks.

Start it with `NVIM_APPNAME=nvim-next nvim`.

## Layout

- One editor window. There is no tab bar, no start screen, and no sidebar.
- With no file, Neovim opens the last file of this folder. If there is none, you get an empty buffer.
- The winbar at the top shows the path: `frontend / src / pages / EvaluationPage.tsx ●`.
  Folders are dim. The dot means "not saved".
- In tmux, Neovim has no status line. It writes its status into the tmux pane option `@nvim_status`.
  The tmux status line shows it. Outside tmux, Neovim shows one status line at the bottom.
- Pickers, grep, buffers and the file tree open as floats in the middle of the screen.

## Keys

Leader is Space.

| Key | What it does |
| --- | --- |
| `<leader><leader>` | Find a file |
| `<leader>,` | Open buffers, most recent first |
| `<leader>/` | Grep |
| `<leader>e` | File tree in a float. Picking a file closes it. |
| `-` | Oil: this folder as text, in the current window |
| `<leader>p` | Pin or unpin the current file (pins are per folder) |
| `<leader>1` .. `<leader>4` | Open pinned file 1 .. 4 |
| `<leader>P` | Show the pins |
| `<leader>bd` | Delete the buffer, keep the window |
| `<leader>a` | Open or close the agent pane (Claude) on the right |
| `C-h` `C-j` `C-k` `C-l` | Move between Neovim windows and tmux panes |
| `<leader>R` or `<leader>gR` | Pick a Lane task and review it |
| `:LaneReview` | Review the Lane task of this folder. `:LaneReview!` shows all files. |
| `<leader>L` | Lane Inbox |
| `<leader>rt` | Lane tasks sidebar |
| `<leader>gg` | Lazygit |
| `<leader>gb` | Line blame on or off |
| `<leader>gd` | Diff view of the working tree |
| `<leader>uC` | Theme picker (all apps) |
| `<leader>ub` | Light or dark theme (all apps) |
| `<leader>uf` | Format on save on or off |
| `gd` `gy` `K` `grn` `gra` `grr` | Definition, type, hover, rename, code action, references |
| `<leader>cx` | Problems in this file |

Press Space and wait to see all keys (which-key).

### Keys in a review

These keys work in the diff windows and the file list of a review.

| Key | What it does |
| --- | --- |
| `<leader>rx` | Mark the file as read, go to the next file |
| `<leader>rc` | Add a note |
| `<leader>ro` | Notes list |
| `<leader>ry` | Copy the notes for Lane |
| `<leader>rS` | Send the notes to Lane (Claude fixes them) |
| `<leader>rP` | Approve and open a PR |
| `<leader>rv` | Focus mode (one pane) |
| `<leader>rk` | Spec checklist |
| `<leader>rf` | Code only or all files |
| `<leader>re` `<leader>rq` `<leader>r?` | Review Buddy: explain, quiz, ask |
| `R` / `q` | Reload / close the review |

In the file list: `<CR>` opens a file, `x` marks it read, `f` filters, `]` `[` `A` step through commits.

## Parts

- `init.lua`: options, lazy.nvim, then the modules below.
- `lua/next/options.lua`: editor options.
- `lua/next/keymaps.lua`: global keys.
- `lua/next/autocmds.lua`: cursorline, last position, treesitter, last file of the folder.
- `lua/next/winbar.lua`: the path line at the top.
- `lua/next/status.lua`: the status for tmux (`@nvim_status`), or the own status line outside tmux.
- `lua/next/pins.lua`: pinned files. They are stored in `stdpath("data")/pins.json`.
- `lua/next/agent.lua`: the agent pane. `$NVIM_NEXT_AGENT_CMD` changes the command (default `claude`).
- `lua/next/tree.lua`: the file tree float.
- `lua/next/lane.lua`: `:LaneReview` and the task picker.
- `lua/next/theme.lua`: reads the shared theme and watches it for changes.
- `lua/next/highlights.lua` and `colors/palette.lua`: one colorscheme for every theme.
- `lua/plugins/*.lua`: plugin specs.
- `lua/review/*.lua`: the Lane review, copied from the classic config.

## Theme

The `theme` shell command writes the theme id to `~/.local/state/theme/current`.
Neovim reads it, then reads `~/.config/theme/themes/<id>.sh`.
If that file does not exist, Neovim looks in `~/dotfiles-next/theme/.config/theme/themes/`.
`$NVIM_NEXT_THEME_DIR` comes first, for tests.
Neovim watches the state folder, so a theme change shows at once.

The `style` field sets the syntax look:

- `ink` (Paper): calm and almost one color. Keywords are bold. Red is only for errors and matches.
- `mono` (Phosphor): amber keywords, bright bold function names.
- `color` (the default): a normal colored scheme.

## Tools

- Language servers and formatters come from the classic Mason folder `~/.local/share/nvim/mason/bin`.
- Treesitter parsers come from the classic folder `~/.local/share/nvim/site`.
- Format on save is on, as in the classic config.
