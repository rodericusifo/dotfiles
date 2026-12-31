# =========================
# ENVIRONMENT
# =========================

# Homebrew first, so every tool below is found in PATH
for _brew in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
  if [[ -x "$_brew" ]]; then
    eval "$("$_brew" shellenv)"
    break
  fi
done
unset _brew

typeset -U path fpath  # no duplicate entries
[[ -f "$HOME/.exports" ]] && source "$HOME/.exports"
(( $+commands[fnm] )) && eval "$(fnm env --shell zsh)"

# =========================
# HISTORY & OPTIONS
# =========================

HISTFILE="$HOME/.zsh_history"
HISTSIZE=50000
SAVEHIST=10000
setopt extended_history hist_expire_dups_first hist_ignore_dups hist_ignore_space hist_verify share_history
setopt auto_cd auto_pushd pushd_ignore_dups interactive_comments

# =========================
# KEY BINDINGS
# =========================

bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
bindkey '^[[A' up-line-or-beginning-search
bindkey '^[OA' up-line-or-beginning-search
bindkey '^[[B' down-line-or-beginning-search
bindkey '^[OB' down-line-or-beginning-search
bindkey '^[[H' beginning-of-line
bindkey '^[[F' end-of-line
bindkey '^[[3~' delete-char
bindkey '^[[1;5C' forward-word
bindkey '^[[1;5D' backward-word

# Esc Esc: toggle sudo
sudo-toggle() {
  [[ -z "$BUFFER" ]] && BUFFER="$(fc -ln -1)"
  if [[ "$BUFFER" == sudo\ * ]]; then
    BUFFER="${BUFFER#sudo }"
  else
    BUFFER="sudo $BUFFER"
  fi
  zle end-of-line
}
zle -N sudo-toggle
bindkey '\e\e' sudo-toggle

# =========================
# COMPLETION
# =========================

# Cache completions for tools that generate their own
_comp_dir="$HOME/.cache/zsh/completions"
[[ -d "$_comp_dir" ]] || mkdir -p "$_comp_dir"
for _tool in docker kubectl; do
  if (( $+commands[$_tool] )) && [[ ! "$_comp_dir/_$_tool" -nt "${commands[$_tool]}" ]]; then
    "$_tool" completion zsh >|"$_comp_dir/.$_tool.tmp" 2>/dev/null &&
      command mv -f "$_comp_dir/.$_tool.tmp" "$_comp_dir/_$_tool"
  fi
done
fpath=("$_comp_dir" $fpath)

# Full compinit at most once a day, cached otherwise
autoload -Uz compinit
_zcompdump="$HOME/.cache/zsh/zcompdump"
_fresh=("$_zcompdump"(N.mh-24))
if (( $#_fresh )); then
  compinit -C -d "$_zcompdump"
else
  compinit -i -d "$_zcompdump" && touch "$_zcompdump"
fi
unset _comp_dir _tool _zcompdump _fresh

zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'
zstyle ':completion:*' menu no

# fzf key bindings; must load before fzf-tab, which takes over Tab
if (( $+commands[fzf] )); then
  if _fzf_init="$(fzf --zsh 2>/dev/null)"; then
    eval "$_fzf_init"
  elif [[ -r /usr/share/doc/fzf/examples/key-bindings.zsh ]]; then
    source /usr/share/doc/fzf/examples/key-bindings.zsh  # older Debian/Ubuntu
  fi
  unset _fzf_init
fi

# =========================
# FZF-TAB CONFIGURATION
# =========================

zstyle ':fzf-tab:*' fzf-flags \
  --color=bg+:-1,fg+:#d0d0d0,hl+:#5fd7ff \
  --bind=tab:accept \
  --height=60% \
  --layout=reverse \
  --border=rounded \
  --info=inline \
  --preview-window=right:50%:wrap

zstyle ':completion:*:git-checkout:*' sort false
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':fzf-tab:*' switch-group ',' '.'

# PREVIEW CUSTOMIZATION
if command -v eza &> /dev/null; then
  zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza --tree --level=2 --color=always --icons=always $realpath'
else
  zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls -1 --color=always $realpath'
fi

zstyle ':fzf-tab:complete:(ls|eza):*' fzf-preview \
  'eza -1 --color=always --icons=always $realpath 2>/dev/null || ls -1 $realpath'

zstyle ':fzf-tab:complete:(cat|bat|nano|vim|nvim|less|code):*' fzf-preview \
  'if [ -f $realpath ]; then bat --color=always --line-range :500 $realpath 2>/dev/null || head -n 100 $realpath; elif [ -d $realpath ]; then eza --tree --level=2 --color=always --icons=always $realpath 2>/dev/null || ls -1 $realpath; fi'

# System Process Preview (Cross-Platform OS Check)
if [[ "$OSTYPE" == "darwin"* ]]; then
  zstyle ':fzf-tab:complete:kill:argument-rest' fzf-preview 'ps -p $word -o command='
else
  zstyle ':fzf-tab:complete:kill:argument-rest' fzf-preview 'ps --pid=$word -o cmd --no-headers'
fi
zstyle ':fzf-tab:complete:kill:argument-rest' fzf-flags --preview-window=down:3:wrap

zstyle ':fzf-tab:complete:(-parameter-|-brace-parameter-|export|unset):*' fzf-preview 'echo ${(P)word}'
zstyle ':fzf-tab:complete:man:*' fzf-preview 'MANPAGER=cat man ${word%%\(*} 2>/dev/null'
zstyle ':fzf-tab:complete:-command-:*' fzf-preview 'MANPAGER=cat man ${word%%\(*} 2>/dev/null'
zstyle ':fzf-tab:complete:git-(add|diff|restore):*' fzf-preview 'git diff $word | delta 2>/dev/null || git diff $word'
zstyle ':fzf-tab:complete:git-log:*' fzf-preview 'git show $word'
zstyle ':fzf-tab:complete:git-checkout:*' fzf-preview 'git log -n 5 --oneline --color=always $word'

# =========================
# ANTIDOTE PLUGIN MANAGER
# =========================

zsh_plugins="$HOME/.zsh_plugins"
if [[ -d "$HOME/.antidote/functions" && -f "${zsh_plugins}.txt" ]]; then
  fpath=("$HOME/.antidote/functions" $fpath)
  autoload -Uz antidote

  # Rebuild only when the plugin list changes; keep the old file on failure
  if [[ ! "${zsh_plugins}.zsh" -nt "${zsh_plugins}.txt" ]]; then
    antidote bundle <"${zsh_plugins}.txt" >|"${zsh_plugins}.zsh.tmp" &&
      command mv -f "${zsh_plugins}.zsh.tmp" "${zsh_plugins}.zsh"
  fi
fi
[[ -r "${zsh_plugins}.zsh" ]] && source "${zsh_plugins}.zsh"
unset zsh_plugins

# =========================
# ALIASES, TOOLS & PROMPT
# =========================

if [[ "$OSTYPE" == darwin* ]]; then
  alias ls='ls -G'
else
  alias ls='ls --color=auto'
fi
alias ll='ls -lh'
alias la='ls -lAh'
[[ -f "$HOME/.aliases" ]] && source "$HOME/.aliases"

# Required by the git-aliases plugin (ggp, ggl, gpsup, ...)
git_current_branch() {
  command git symbolic-ref --quiet --short HEAD 2>/dev/null ||
    command git rev-parse --short HEAD 2>/dev/null
}

# Copy stdin to the clipboard (macOS / Wayland / X11)
_clip() {
  if (( $+commands[pbcopy] )); then pbcopy
  elif (( $+commands[wl-copy] )); then wl-copy
  elif (( $+commands[xclip] )); then xclip -selection clipboard
  else print -ru2 "No clipboard tool found (pbcopy, wl-copy, xclip)"; return 1
  fi
}

# Copy the absolute path of a file or directory (default: current directory)
copypath() { print -rn -- "${${1:-.}:A}" | _clip }

# Copy the contents of a file
copyfile() {
  [[ -f "$1" ]] || { print -ru2 "Usage: copyfile <file>"; return 1 }
  _clip <"$1"
}

# Extract each archive into a new directory named after it
extract() {
  local file dir ret=0
  (( $# )) || { print -ru2 "Usage: extract <archive>..."; return 1 }
  for file in "$@"; do
    [[ -f "$file" ]] || { print -ru2 "extract: not a file: $file"; ret=1; continue }
    file="${file:A}"
    dir="./${${file:t:r}%.tar}"
    [[ -e "$dir" ]] && { print -ru2 "extract: already exists: $dir"; ret=1; continue }
    mkdir -- "$dir" || { ret=1; continue }
    case "${file:l}" in
      *.tar|*.tar.*|*.tgz|*.tbz2|*.txz) tar -xf "$file" -C "$dir" ;;
      *.zip|*.jar) unzip -q "$file" -d "$dir" ;;
      *.7z|*.rar) 7z x "$file" "-o$dir" ;;
      *.gz) gunzip -c "$file" >"$dir/${file:t:r}" ;;
      *) print -ru2 "extract: unsupported format: $file"; false ;;
    esac || { ret=1; rmdir -- "$dir" 2>/dev/null; continue }
    print -r -- "Extracted to $dir"
  done
  return $ret
}

(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"
(( $+commands[oh-my-posh] )) && eval "$(oh-my-posh init zsh --config "$OH_MY_POSH_THEME")"

# Machine-specific settings (not tracked in the repo)
[[ -f "$HOME/.zshrc.local" ]] && source "$HOME/.zshrc.local"
true
