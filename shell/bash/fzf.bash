# fzf — Bash-specific integration.
# The key bindings are readline (`bind`) + READLINE_LINE macros, so they
# cannot be shared with zsh. Let fzf generate the bindings for this shell,
# then add the custom Ctrl-O widget on top.
if [[ $- == *i* ]]; then
  eval "$(fzf --bash)"

  # Ctrl-O — pick a zoxide directory and insert the command at the prompt.
  bind -m emacs-standard '"\C-o": " \C-b\C-k \C-u`__fzf_z_plus__`\e\C-e\er\C-m\C-y\C-h\e \C-y\ey\C-x\C-x\C-d\C-h"'
  bind -m vi-command '"\C-o": "\C-z\C-o\C-z"'
  bind -m vi-insert '"\C-o": "\C-z\C-o\C-z"'
fi
