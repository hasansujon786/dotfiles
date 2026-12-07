# fzf — Zsh-specific integration.
# Zsh uses ZLE (`bindkey`) instead of bash's readline `bind`, and fzf ships
# separate zsh bindings. Custom widgets are registered with `zle -N`.
if [[ -o interactive ]]; then
  eval "$(fzf --zsh)"

  # Ctrl-O — pick a zoxide directory, insert and run the command at the prompt.
  __fzf_z_plus_widget() {
    local cmd
    cmd="$(__fzf_z_plus__)" || return
    [[ -z "$cmd" ]] && return
    LBUFFER+="$cmd"
    zle accept-line
  }
  zle -N __fzf_z_plus_widget
  bindkey '^O' __fzf_z_plus_widget
  bindkey -M viins '^O' __fzf_z_plus_widget 2>/dev/null
  bindkey -M vicmd '^O' __fzf_z_plus_widget 2>/dev/null
fi
