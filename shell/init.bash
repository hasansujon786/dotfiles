source "$HOME/dotfiles/shell/core/fzf.sh"
source "$HOME/dotfiles/shell/bash/fzf.bash"
source "$HOME/dotfiles/shell/core/aliases.sh"
source "$HOME/dotfiles/shell/core/env.sh"

eval "$(zoxide init bash)"

[ -f /usr/share/bash-completion/bash_completion ] && source /usr/share/bash-completion/bash_completion
