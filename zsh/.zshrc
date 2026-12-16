# zsh. Prompt: Starship. Colors: the theme system ("theme" command).
# Backups: ~/.config/ui-backups/

# --- PATH ---------------------------------------------------------------------
export PATH="$HOME/.local/bin:$HOME/.lane/bin:$HOME/.tmuxifier/bin:$HOME/.opencode/bin:$PATH:/usr/local/go/bin"

# Machine-local settings (not in the repo): work folders and names.
[[ -f ~/.config/local/env.sh ]] && { set -a; source ~/.config/local/env.sh; set +a; }

# --- Oh My Zsh ----------------------------------------------------------------
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME=""   # the prompt is Starship
# git: git aliases (gst, gco, ...)   sudo: Esc Esc adds sudo   extract: unpack any archive
# fzf: Ctrl-r history, Ctrl-t files, Alt-c folders
# zsh-autosuggestions: gray suggestions from history (→ accepts)
# zsh-syntax-highlighting: green / red commands as you type (keep it last)
plugins=(git sudo extract fzf zsh-autosuggestions zsh-syntax-highlighting)
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
source "$ZSH/oh-my-zsh.sh"

# --- History --------------------------------------------------------------------
HISTSIZE=100000
SAVEHIST=100000
setopt share_history hist_ignore_all_dups hist_ignore_space hist_reduce_blanks extended_history
unsetopt BEEP

# --- Completion menu --------------------------------------------------------------
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}' 'r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*:descriptions' format '%F{8}── %d%f'
zstyle ':completion:*' group-name ''

# --- Theme (Ghostty, tmux, prompt, fzf, Neovim) -------------------------------------
# "theme" opens the picker. The shell reloads the colors when the theme changes.
_theme_file="${XDG_STATE_HOME:-$HOME/.local/state}/theme/zsh.sh"
[[ -f $_theme_file ]] || theme init
FZF_BASE_OPTS="--layout=reverse --height=50% --border=rounded --info=inline-right --prompt='❯ ' --pointer='▌' --marker='✓'"
zmodload -F zsh/stat b:zstat
typeset -g _theme_stamp=0
_theme_sync() {
  local m; zstat -A m +mtime "$_theme_file" 2>/dev/null || return
  (( m == _theme_stamp )) && return
  _theme_stamp=$m
  source "$_theme_file"
  export FZF_DEFAULT_OPTS="$FZF_BASE_OPTS $FZF_THEME_OPTS"
}
_theme_sync
autoload -Uz add-zsh-hook
add-zsh-hook precmd _theme_sync

# --- Keys -------------------------------------------------------------------------
bindkey -s '^f' 'tmux-sessionizer\n'

# --- Tools ------------------------------------------------------------------------
eval "$(starship init zsh)"
eval "$(tmuxifier init -)"
eval "$(zoxide init zsh)"

# Node: put the newest installed Node on PATH now, and load nvm itself only when
# you run "nvm" (loading it at startup took about 2.5 seconds).
export NVM_DIR="$HOME/.nvm"
_nvm_node=( "$NVM_DIR"/versions/node/*(N/On[1]) )
[[ -n $_nvm_node ]] && export PATH="$_nvm_node/bin:$PATH"
unset _nvm_node
nvm() {
  unfunction nvm
  [ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"
  [ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"
  nvm "$@"
}

# Python
export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init - zsh)"
export UV_SYSTEM_CERTS=1

# --- Environment ------------------------------------------------------------------
export LIBVA_DRIVER_NAME=iHD
# Use the system CA bundle (includes the corporate CA) for AWS CLI, boto3, Python and Node
export AWS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
export SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
export REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
export NODE_EXTRA_CA_CERTS=/etc/ssl/certs/ca-certificates.crt

# --- Aliases ----------------------------------------------------------------------
alias claude-work='CLAUDE_CONFIG_DIR=~/.claude-work claude'
alias claude-personal='CLAUDE_CONFIG_DIR=~/.claude-personal claude'
alias awsauth='source ~/.scripts/aws.sh'
