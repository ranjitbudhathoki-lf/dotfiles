# Neovim guide: Lane review and IDE setup

`<leader>` is the Space key. "Panel" is the file list on the left of a review.

## 1. Daily flow

1. **See what waits.** The tmux bar shows `● N to review`. Press `<leader>L` (or `i` on the start screen) to open the Lane Inbox.
2. **Open a task.** In the Inbox, move to a task and press `<CR>`. Or press `<leader>gR` and pick a task by name.
3. **Read the spec first.** Press `<leader>rk`. The checklist shows what the task must do.
4. **Review file by file.** Read the diff. Press `<leader>rx` to mark the file as read and go to the next file. Press `u` in the panel to see only the files you did not read.
5. **Write notes.** Press `<leader>rc` on a line (or on selected lines) and type the note.
6. **Tick the spec.** In the checklist, press `x` on each behavior that the code does.
7. **Finish.**
   - Notes are open: press `<leader>rS`. Claude starts in the task worktree and fixes them.
   - All files are read and no note is open: press `<leader>rP` to open a PR.
8. **Close.** Press `q`.
9. **Check Lane's answer.** When the Inbox shows NOTES ANSWERED?, press `<CR>`. The review shows only what changed since you sent the notes.

## 2. Lane Inbox (`<leader>L`)

The Inbox lists the Lane tasks of all repos (for example app-frontend, app-backend). It hides tasks that are merged.

Tasks are in sections by state (most urgent first). Each task shows its repo. On a wide screen, a preview pane on the right shows the task under the cursor: state, base, tests, commits, and files (✓ = read).

| State | Meaning |
|---|---|
| NOTES ANSWERED? | Lane made commits after you sent notes. Check them. |
| NEEDS REVIEW | Lane finished. You have not started. |
| IN REVIEW n% | You read some files. |
| READY FOR PR | All files read, no open notes. |
| N NOTES SENT | You sent notes. Lane works on them. |
| LANE WORKING | Lane did not finish the task yet. |
| STALE | No change for 14 days. |

| Key | Action |
|---|---|
| `j` / `k` | Next / previous task |
| `<CR>` | Open the review |
| `c` | Show the commits |
| `t` | Run the task's tests in a terminal |
| `p` | Create a PR (gh asks first) |
| `n` | Open your notes |
| `P` | Preview pane on / off |
| `R` | Refresh |
| `q` | Close |

A NOTES ANSWERED? task opens in "since your review" mode. Press `s` in the panel to see the whole task.

**Tasks sidebar.** `<leader>rt` shows the same tasks as a narrow list on the left, next to your code. `<CR>` opens the review, `R` refreshes, `L` opens the full Inbox, `q` closes.

A toast appears when Lane finishes a task.

## 3. Open a review (`<leader>gR`)

A picker shows each task with its title, branch, base, and age. Type to search.

| Key in the picker | Action |
|---|---|
| `<CR>` | Open, code only (`docs/` hidden) |
| `<C-a>` | Open, all files |
| `<C-b>` | Choose another base branch |

The base is the commit where Lane started the task. So you see only this task's changes.
`<leader>gC` shows the branch commits instead.

## 4. The review screen

Left: the panel. Middle: OLD (before). Right: NEW (the real file, so LSP works).

The panel shows:
- the task title, `base ← branch`, and the number of commits
- a progress bar: files read / files
- test results and critic flags from Lane
- a filter box
- groups: CODE, TESTS, CONFIG, DOCS & LANE (folded)
- one row per folder, then its files
- the commit timeline at the bottom

File rows:
- name color: yellow = modified, green = added, red = deleted
- `✓` and gray = read
- stripe on the left: yellow = medium risk, red = high risk (Code and Config only)
- `+N −N` = lines added and removed

### Keys in the panel

| Key | Action |
|---|---|
| `<CR>` | Open the file and go to the NEW side |
| `x` | Mark as read / unread |
| `f` | Filter files by name |
| `F` | Clear the filter |
| `u` | Unread files only / all files |
| `s` | Only the changes since your review / whole task |
| `w` | Hide / show changes that are only white space |
| `]` / `[` | Next / previous commit |
| `A` | All commits again |
| `<CR>` on a group or folder | Fold / unfold |
| `i` | Tree / flat list |

When a mode is on, the panel shows it under the header, for example `◆ since your review · unread only`. `✎2` after a file name means 2 open notes on that file.

### Keys in the diff windows

| Key | Action |
|---|---|
| `]c` / `[c` | Next / previous change |
| `<leader>rx` | Mark read, go to the next file |
| `gd` | Go to the definition (in the real files) |
| `Ctrl-o` | Go back to where you were |
| `<leader>e` | Go to the panel |
| `gp` / `gP` | Peek definition / references in a box |

### Keys in both

| Key | Action |
|---|---|
| `q` | Close the review |
| `R` | Reload (new commits from Lane) |
| `<leader>rf` | Code only / all files |
| `<leader>rs` | Search files by name |
| `<leader>r/` | Filter the file list |
| `<leader>rn` / `<leader>rp` / `<leader>ra` | Next / previous / all commits |
| `<leader>rv` | Focus mode |
| `<leader>rk` | Spec checklist |
| `<leader>ro` | Notes list |
| `<leader>ru` / `<leader>rl` / `<leader>rw` | Unread only / since your review / white space (same as `u` / `s` / `w`) |

The review updates by itself (every 2 seconds) when Lane changes or commits files. Brand-new files that are not in git yet show after Lane commits them, or when you press `R`.

## 5. Focus mode (`<leader>rv`)

One pane shows the real file. Added lines are green. Deleted lines show in red inside the code. Use it for small changes or a narrow screen.

| Key | Action |
|---|---|
| `]f` | Next unread file |
| `[f` | Previous file |
| `<leader>rx` | Mark read, go to the next unread file |
| `]c` / `[c` | Next / previous change |
| `q` | Back to the two-pane review, on the same file |

## 6. Spec checklist (`<leader>rk`)

A split on the right lists each behavior of the task (B-1, B-2 …).

| Key | Action |
|---|---|
| `x` | Tick / untick |
| `<CR>` | Open the test for this behavior (`test_b2_…`) |
| `K` | Show the full text |
| `q` | Close the checklist |

Ticks are saved. They stay when you open the review again.

## 7. Notes

| Key | Action |
|---|---|
| `<leader>rc` | Add a note on this line. Select lines first for a range. |
| `<leader>ro` | Notes list at the bottom of the review (press again to close) |
| `<leader>ry` | Copy the notes, to paste them by hand |
| `<leader>rS` | Send the open notes to Lane |

Notes show at the end of their line in the diff.

Keys in the notes list:

| Key | Action |
|---|---|
| `<CR>` | Go to the note in the diff |
| `x` | Mark the note done / open |
| `e` | Edit the notes file (Markdown) |
| `r` | Reload |
| `q` | Close |

`<leader>rS` starts Claude in the task worktree with your notes. In tmux, it opens a new window named `fix:<task>`. Claude follows the repo's Lane rules and commits the fixes. When the new commits arrive, the Inbox shows NOTES ANSWERED?.

Sending (or copying) notes also saves the branch's last commit. `s` in the panel uses it to show only what Lane changed after your review.

## 8. Open a PR (`<leader>rP`)

1. Neovim builds the PR text from the task title, the behavior spec, the tests, and your review count.
2. A question shows `branch → base`. It warns about unread files or open notes.
3. Choose:
   - **Create PR**: `gh pr create` runs in a terminal.
   - **Edit in browser**: GitHub opens with the text filled in. You submit it there.
   - **Cancel**.

The base is the task's `base_ref` branch (for example `PROJ-180`).

## 9. Review Buddy (Claude explains)

| Key | Action |
|---|---|
| `<leader>re` | Explain the change under the cursor (or the selected lines) |
| `<leader>r?` | Ask a question about it |
| `<leader>rq` | Quiz: `a` / `b` / `c` to answer, `n` next, `y` at the end marks the file as read |

The answer opens in a box on the right. `d` docks it as a split (it stays while you move in the diff); `d` again makes it a box. `q` or `Esc` closes it. Each call uses your Claude usage.

## 10. Editor (normal work)

### Start screen

Neovim opens on a start screen with two columns (one column in a narrow window).
- Left: project, branch, number of changed files, and the main keys.
- Right: Lane tasks that wait for your review (newest 5), recent files of this project, git status.

| Key | Action |
|---|---|
| `i` | Lane Inbox |
| `v` | Review a Lane task |
| `f` / `r` / `g` | Find file / recent files / find text |
| `e` | Explorer |
| `a` | Claude |
| `s` | Restore the last session |
| `c` / `l` / `q` | Config / plugins / quit |
| `1`–`6` | Open a recent file |

### Files and search

| Key | Action |
|---|---|
| `<C-p>` | Go to file (palette). Only files of this folder; no `.venv` or `node_modules`. |
| `<C-e>` | Recent files, with a preview |
| `<C-S-p>` | Command palette |
| `<leader>e` | Explorer (sidebar). `/` shows a search box, `Esc` hides it. |
| `<leader>sj` | Recent locations (jump list) |
| `<leader>su` | Local history of this file (undo tree) |
| `<leader>sr` | Search and replace (sidebar on the right) |
| `<leader>;` | Pick from the breadcrumbs |

### Code

| Key | Action |
|---|---|
| `gd` | Go to definition |
| `gp` / `gP` | Peek definition / references in a box |
| `Ctrl-o` | Go back |
| `<leader>uh` | Inlay hints on / off |
| `<leader>ut` | Sticky scroll on / off |
| `<leader>gb` | Line blame on / off |
| `<leader>cs` | Outline: symbols of this file on the right |
| `<leader>um` | Rendered Markdown on / off |
| `<leader>uL` | Relative line numbers on / off (also in the review). The cursor line shows its real number. |

Markdown files show headings, tables, and code blocks rendered. In a review diff they stay plain text.

### Tests

| Key | Action |
|---|---|
| `<leader>tr` | Run the nearest test |
| `<leader>tt` | Run this test file |
| `<leader>ts` | Test tree (summary) |
| `<leader>to` | Output of the last test |

Python tests use the project's `.venv` and skip integration tests. TypeScript tests use Vitest.

TypeScript files show reference counts above functions.

### Panels

| Key | Action |
|---|---|
| `<leader>j` | Bottom panel: TERMINAL · PROBLEMS · TESTS · OUTPUT |
| ``<C-`>`` or `<C-/>` | Bottom panel on TERMINAL, show / hide (in tmux, use `<C-/>`) |
| `<leader>wm` | Make this split full size / back |
| `<leader>ac` | Claude panel on the right |
| `<leader>aa` / `<leader>ad` | Accept / reject Claude's edit |
| `<leader>xx` | Problems list (Trouble) |
| `<leader>uz` | Zen mode |

In the bottom panel (normal mode): `<Tab>` / `<S-Tab>` change the tab, `q` hides the panel. Click a tab name to switch.
- PROBLEMS: errors and warnings of the open files. `<CR>` goes to the line.
- TESTS: `r` runs all tests of the project.
- OUTPUT: past notifications and messages. `r` reloads.

### Tabs

- Click `✕` on a tab, or press `<leader>bd`, to close a file.
- `●` on a tab means the file is not saved.
- **Preview tab** (italic, at the right end): a file you only looked at. The next file you open replaces it. It becomes a normal tab when you edit or save it, or press `<leader>bk`.
- At most 8 tabs. When you open a 9th file, the oldest saved tab that is not pinned and not on screen closes.
- A tab shows only errors (` 3`). Warnings show in the status bar.
- The right end of the tab bar has `⌕ <project>`: click it to go to a file. Then errors and warnings of this file: `✖ 2 ⚠ 5`.
- The tab bar hides during a review.

## 11. Look and settings

### Themes

One theme colors Ghostty, tmux, the prompt, fzf, and Neovim. A change shows at once in every open window.

| Key or command | Action |
|---|---|
| `theme` (shell), `Ctrl-s T` (tmux), `<leader>uC` (Neovim) | Open the theme picker. Move to a theme to try it. `Enter` keeps it. `Esc` goes back. |
| `Ctrl-s L` (tmux), `<leader>ub` (Neovim), `theme toggle` | Switch between a dark theme and its light theme |
| `theme <id>` | Apply a theme directly, for example `theme kanagawa`. `theme list` shows the ids. |

Themes: Tokyo Night (default), Catppuccin Mocha, Kanagawa, Rosé Pine Moon, Everforest, Gruvbox Material, Nord. Light: Tokyo Night Day, Catppuccin Latte, Rosé Pine Dawn.

To add a theme, copy a file in `~/.config/theme/themes/` and change the 12 colors and the two names (`ghostty`, `nvim`). `ghostty +list-themes` shows the Ghostty names.

### tmux

The bar is at the top. Neovim's status line stays at the bottom.

| Part of the bar | Meaning |
|---|---|
| Icon at the left | Turns orange after `Ctrl-s`. `COPY` shows in copy mode. |
| Tabs (windows) | The current tab is a filled pill. The icon shows the program. `✦` = Claude runs here. Orange `󰂞` = Claude waits for you (until you open the tab). `󰁌` = a zoomed pane. |
| `● 14 to review` | Lane tasks that wait for your review |
| Project names (sessions) | The current one is highlighted. Orange `●` = Claude waits in that project. Click a name to go there. |

| Key | Action |
|---|---|
| `Ctrl-s Space` | Command palette: search any tmux action |
| `Ctrl-s f` | Switch project (popup) |
| `Ctrl-s g` | lazygit (popup) |
| `Ctrl-s t` | Scratch shell (popup; `exit` closes it) |
| `Ctrl-s \|` or `Ctrl-s -` | Split right or down, in the same folder |
| `Ctrl-s c` | New tab in the same folder |
| `Ctrl-s ,` | Rename the tab. A renamed tab keeps its name. |
| `Ctrl-s z` | Zoom the pane |
| `Ctrl-s [` | Copy mode: `v` selects, `y` copies |
| `Ctrl-s r` | Reload the tmux config |

A tab with more than one pane shows a header on each pane: program and folder.

### Shell

- Gray text after the cursor is a suggestion from your history. `→` accepts it.
- `Ctrl-r` searches the history. `Ctrl-t` finds a file. `Alt-c` goes to a folder.
- `Tab` opens a completion menu. Arrow keys move in it.
- Press `Esc` two times to put `sudo` in front of the command.
- The prompt: folder, branch, and git status. Python version and command time are at the right. A green `❯` means the last command passed. A red `❯` means it failed.

### Files

| Thing | Where |
|---|---|
| Themes | `~/.config/theme/themes/*.sh`, the `theme` command (`~/dotfiles/bin/.local/bin/theme`) |
| Neovim theme code | `lua/ui/theme.lua`, `lua/plugins/colorschemes.lua` |
| Custom colors | `lua/ui/colors.lua` |
| Tabs, statusline, editor plugins | `lua/plugins/ui-ide.lua` |
| Preview tabs, tab limit | `lua/ui/tabs.lua` (`max_tabs`) |
| Bottom panel | `lua/ui/panel.lua` |
| Markdown, tests | `lua/plugins/ide-extras.lua` |
| Review | `lua/plugins/diffview.lua`, `lua/review/*.lua` |
| Line height, font | `~/dotfiles/ghostty/.config/ghostty/config` (`adjust-cell-height`) |
| tmux | `~/dotfiles/tmux/.tmux.conf`; colors: `~/dotfiles/tmux/.config/tmux/theme-styles.conf` |
| Command palette | `~/dotfiles/bin/.local/bin/tmux-palette` |
| zsh | `~/.zshrc` |
| Prompt | `~/.config/starship.toml`. After an edit, run `theme $(theme current)`. |
| Review count script | `~/.local/bin/lane-review-count` |

- Ghostty: `Ctrl+Shift+,` reloads the config. `Ctrl+Enter` or `F11` toggles full screen. The title bar hides when the window is maximized.
- The bell: a Claude Code hook rings the bell when Claude waits for you (see `~/.claude/settings.json`).
- Old setups: `~/.config/ui-backups/`.

## 12. Problems

| Problem | Fix |
|---|---|
| The review shows no files | Lane may have merged the task. Try `<C-b>` in the picker and pick another base. |
| New Lane commits or new files do not show | Press `R`. In one-commit mode, press `A` first. |
| `` <C-`> `` does nothing in tmux | Use `<C-/>`. |
| Focus mode says it needs a worktree | It works only for Lane worktrees. Use the two-pane review. |
| Colors look wrong after an update | Run `theme $(theme current)`, then restart Neovim. |
| The tmux bar looks old | Press `Ctrl-s r`. |
| A tab closed by itself | It was a preview tab or the 9th tab. `Ctrl-o` goes back to it. Edit a file or press `<leader>bk` to keep it. |
| White space changes stay hidden | Press `w` in the panel. Closing the review also shows them again. |
