# zsh, "next" UI. No Oh My Zsh: the few parts in use load directly (startup is faster).
# Prompt: Starship, one line, transient. Colors: the theme system ("theme" command).
# Go back to the classic UI: ui-switch classic
# Backups: ~/.config/ui-backups/

# --- PATH ---------------------------------------------------------------------
export PATH="$HOME/.local/bin:$HOME/.lane/bin:$HOME/.tmuxifier/bin:$HOME/.opencode/bin:$PATH:/usr/local/go/bin"

# Machine-local settings (not in the repo): work folders and names.
[[ -f ~/.config/local/env.sh ]] && { set -a; source ~/.config/local/env.sh; set +a; }

# --- Completion and plugins ----------------------------------------------------
autoload -Uz compinit
# Full check once a day; else load the saved dump (much faster).
() {
  setopt local_options extended_glob
  local dump=${ZDOTDIR:-$HOME}/.zcompdump
  if [[ ! -f $dump || -n $dump(#qN.mh+24) ]]; then compinit -d $dump; else compinit -C -d $dump; fi
}
OMZ="$HOME/.oh-my-zsh"
# git aliases (gst, gco, gcm, ...) and "extract" (unpack any archive), from Oh My Zsh's files.
source "$OMZ/lib/git.zsh"
source "$OMZ/plugins/git/git.plugin.zsh"
source "$OMZ/plugins/extract/extract.plugin.zsh"
# fzf: Ctrl-r history, Ctrl-t files, Alt-c folders.
source /usr/share/doc/fzf/examples/key-bindings.zsh
source /usr/share/doc/fzf/examples/completion.zsh
# Gray suggestions from history (→ accepts).
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
source "$OMZ/custom/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh"

# --- Shell basics (these came from Oh My Zsh before) ----------------------------
setopt auto_cd auto_pushd pushd_ignore_dups interactive_comments
bindkey -e
bindkey '^[[H' beginning-of-line '^[[F' end-of-line '^[[3~' delete-char
bindkey '^[[1;5C' forward-word '^[[1;5D' backward-word
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search; zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search '^[[B' down-line-or-beginning-search
alias ls='ls --color=auto' ll='ls -lh' la='ls -lAh' grep='grep --color=auto'
alias ..='cd ..' ...='cd ../..'
# Esc Esc puts "sudo" in front of the command.
_sudo_line() { [[ -z $BUFFER ]] && zle up-history; [[ $BUFFER == sudo\ * ]] && BUFFER=${BUFFER#sudo } || BUFFER="sudo $BUFFER"; zle end-of-line; }
zle -N _sudo_line; bindkey '\e\e' _sudo_line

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

# --- Neovim -----------------------------------------------------------------------
# The next UI uses its own Neovim config (~/.config/nvim-next). The classic one stays.
export NVIM_APPNAME=nvim-next EDITOR=nvim VISUAL=nvim
alias nvim-classic='NVIM_APPNAME=nvim nvim'

# --- Keys -------------------------------------------------------------------------
bindkey -s '^f' 'tmux-sessionizer\n'

# --- Tools ------------------------------------------------------------------------
eval "$(starship init zsh)"
# Transient prompt: after Enter, the full prompt shrinks to "❯", so the scroll history stays clean.
zle-line-init() {
  emulate -L zsh
  [[ $CONTEXT == start ]] || return 0
  while true; do
    zle .recursive-edit
    local -i ret=$?
    [[ $ret == 0 && $KEYS == $'\4' ]] || break
    [[ -o ignore_eof ]] || exit 0
  done
  local saved_prompt=$PROMPT saved_rprompt=$RPROMPT
  PROMPT='%F{8}❯%f ' RPROMPT=''
  zle .reset-prompt
  PROMPT=$saved_prompt RPROMPT=$saved_rprompt
  if (( ret )); then zle .send-break; else zle .accept-line; fi
  return ret
}
zle -N zle-line-init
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
eval "$(pyenv init - --no-rehash zsh)"   # no rehash at startup (it took 0.27 s); run "pyenv rehash" after installs
export UV_SYSTEM_CERTS=1

# --- Environment ------------------------------------------------------------------
export LIBVA_DRIVER_NAME=iHD
# Use the system CA bundle (includes the corporate CA) for AWS CLI, boto3, Python and Node
export AWS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
# Default AWS profile: the MFA session that awsauth writes (awsauth still overrides it per shell)
export AWS_PROFILE='mfa-terminal-1'
export SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
export REQUESTS_CA_BUNDLE=/etc/ssl/certs/ca-certificates.crt
export NODE_EXTRA_CA_CERTS=/etc/ssl/certs/ca-certificates.crt

# --- Aliases ----------------------------------------------------------------------
alias claude-work='CLAUDE_CONFIG_DIR=~/.claude-work claude'
alias claude-personal='CLAUDE_CONFIG_DIR=~/.claude-personal claude'
alias awsauth='source ~/.scripts/aws.sh'

# Green / red commands as you type. Keep this last.
source "$HOME/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
