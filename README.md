# dotfiles

Personal dotfiles for my dev environment, managed with [GNU Stow](https://www.gnu.org/software/stow/).

## What's included

| Tool | Config location |
|------|----------------|
| Neovim (LazyVim) | `~/.config/nvim` |
| tmux | `~/.tmux.conf` |
| Ghostty | `~/.config/ghostty/config` |
| Zsh | `~/.zshrc` |
| Starship prompt | `~/.config/starship.toml` |
| Theme system (10 themes, all apps) | `~/.config/theme`, `~/.local/bin/theme` |
| Scripts (sessionizer, palette, Lane count) | `~/.local/bin` |
| oh-my-zsh (custom) | `~/.oh-my-zsh/custom` |
| tmuxifier (layouts) | `~/.tmuxifier/layouts` |

## Two UIs: classic and next

| UI | Branch | Look |
|----|--------|------|
| classic | `main` (frozen copy: tag `classic-ui`) | Tab bar at the top, LazyVim, Tokyo Night |
| next | `next-ui` | Task rail on the left, one bar at the bottom, minimal Neovim (`nvim-next`), Paper / Phosphor / Slate themes |

```bash
ui-switch            # which UI is active
ui-switch classic    # go back to the classic UI
ui-switch next       # go to the next UI
```

Ghostty and tmux change at once. Restart open shells and Neovim after a switch.

### Next UI keys

| Key | Action |
|-----|--------|
| `Ctrl-s b` | Show / hide the task rail |
| `Ctrl-h` / `Ctrl-l` | Go into the rail / back to the editor |
| `j` `k` `Enter` (rail) | Move, open the task in its own window |
| `r` (rail) | Review the task (`nvim -c LaneReview`) |
| `R` / `q` (rail) | Rescan now / hide the rail |
| `Space Space` | Find a file (float) |
| `Space ,` | Open files, most recent first |
| `Space /` | Find text |
| `Space e` / `-` | File tree float / folder as editable text (oil) |
| `Space p`, `Space 1`-`4` | Pin a file, jump to a pinned file |
| `Space a` | Show / hide a Claude pane on the right |
| `Space R`, `Space L` | Pick a Lane task to review, Lane Inbox |

Details: `nvim-next/.config/nvim-next/README.md`.

## Fresh machine setup

### 1. Install dependencies

```bash
# core tools
sudo apt install git stow tmux zsh zoxide fzf

# starship prompt
curl -sS https://starship.rs/install.sh | sh

# zsh plugins
git clone https://github.com/zsh-users/zsh-autosuggestions ~/.oh-my-zsh/custom/plugins/zsh-autosuggestions
git clone https://github.com/zsh-users/zsh-syntax-highlighting ~/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting

# oh-my-zsh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"

# TPM (tmux plugin manager)
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm

# tmuxifier
git clone https://github.com/jimeh/tmuxifier.git ~/.tmuxifier

# ghostty — download from https://ghostty.org

# neovim — download latest from https://github.com/neovim/neovim/releases
```

### 2. Clone dotfiles

```bash
git clone git@github.com:ranjitbudhathoki/dotfiles.git ~/dotfiles
```

### 3. Stow configs

```bash
cd ~/dotfiles
stow nvim
stow tmux
stow ghostty
stow zsh
stow starship
stow theme
stow bin
stow oh-my-zsh
stow tmuxifier
```

> If any config files already exist at the target location, remove or back them up first:
> ```bash
> mv ~/.zshrc ~/.zshrc.bak
> mv ~/.config/nvim ~/.config/nvim.bak
> # etc.
> ```

### 4. Machine-local settings and theme

Work folders and names stay out of this public repo. Put them in
`~/.config/local/env.sh` (not tracked):

```bash
LANE_REPOS_ROOT="$HOME/code"      # folder with the Lane repos
LANE_REPO_PREFIX=""               # prefix to hide in repo names
PROJECT_DIRS="$HOME/code"         # extra folders for tmux-sessionizer
```

Then pick a theme (Ghostty, tmux, prompt, fzf and Neovim change together):

```bash
theme            # picker with live preview
theme toggle     # dark <-> light
# keep the theme palette out of git diffs of starship.toml:
git config filter.themepalette.clean "sed -e '/^# >>> theme palette/,\$d'"
git config filter.themepalette.smudge cat
```

### 5. Install tmux plugins

Start tmux and press `Ctrl-s I` to install all plugins:
- tmux-resurrect
- tmux-continuum
- vim-tmux-navigator

### 6. Install nvim plugins

Open nvim and run:

```
:Lazy sync
```

### 7. Start tmuxifier sessions

```bash
tmuxifier load teams
tmuxifier load attendance
tmuxifier load core
```

## Tmux shortcuts

The prefix is `Ctrl-s`. The bar is at the top: tabs on the left, sessions on the right.

| Shortcut | Action |
|----------|--------|
| `Ctrl-s Space` | Command palette |
| `Ctrl-s f` | Project picker (sessionizer) |
| `Ctrl-s T` / `Ctrl-s L` | Theme picker / dark-light toggle |
| `Ctrl-s g` | Lazygit popup |
| `Ctrl-s t` | Scratch shell popup |
| `Ctrl-s c` | New window |
| `Ctrl-s \|` / `Ctrl-s -` | Split side by side / top and bottom |
| `Ctrl-s z` | Zoom pane |
| `Ctrl-s r` | Reload config |
| `Ctrl-h/j/k/l` | Navigate panes (vim-tmux-navigator) |

## Neovim shortcuts

| Shortcut | Action |
|----------|--------|
| `<leader>ff` | Find files |
| `<leader>L` | Lane Inbox |
| `<leader>gR` | Review a Lane task (see `nvim/.config/nvim/REVIEW-GUIDE.md`) |
| `<leader>uC` / `<leader>ub` | Theme picker / dark-light toggle |
| `<leader>gg` | Lazygit |
| `<leader>gd` | Diff view |
| `<leader>xx` | Trouble diagnostics |
| `]d` / `[d` | Next/prev diagnostic |
| `]h` / `[h` | Next/prev git hunk |
