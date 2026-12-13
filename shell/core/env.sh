# export REPOES='D:/repoes'
export EDITOR='nvim'

# fzf
# export FZF_DEFAULT_OPTS='--bind "ctrl-y:execute-silent(printf {} | cut -f 2- | wl-copy --trim-newline)"'
export FZF_DEFAULT_COMMAND='fd --type file --follow --hidden --exclude .git'
# $FZF_DEFAULT_OPTS
export FZF_DEFAULT_OPTS='
  --color=fg:-1,fg+:-1,bg:#21252B,bg+:#363C51,hl:#d99a5e,hl+:#d99a5e,marker:#E06C75,pointer:#d99a5e
  --color=query:#d9d9d9,prompt:#97ca72,spinner:#61afef,info:#546178,header:#546178,label:bold:#d99a5e
  --color=separator:#363C51,border:#21252B,preview-border:#111111,gutter:#21252B,scrollbar:#363C51
  --prompt="   " --marker="▸" --pointer="❯" --separator="─" --scrollbar="▐│" --margin=0,8,2
  --border="sharp" --border-label="" --info="inline-right" --height=70% --layout=reverse --cycle --multi
  --preview-window="right:40%" --preview-window="border-left"
  --bind alt-d:preview-down,alt-u:preview-up,alt-a:select-all,alt-A:deselect-all,alt-q:toggle-preview
  --bind tab:down,shift-tab:up,alt-n:down,alt-p:up,alt-i:toggle+down,alt-y:toggle+up,change:top'

export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND "
export FZF_CTRL_T_OPTS='--preview "cat {}"'

export FZF_ALT_C_COMMAND='fd --hidden --type directory --exclude ".git"'
export FZF_ALT_C_OPTS="--bind 'ctrl-r:reload($FZF_ALT_C_COMMAND)' --preview 'ls {}' --border-label='Directory jump'"

export _ZO_FZF_OPTS="$FZF_DEFAULT_OPTS --border-label='zoxide'"

export PATH=$PATH:$HOME/pvim
export PATH="$HOME/.yarn/bin:$HOME/.config/yarn/global/node_modules/.bin:$PATH"
export PATH="$HOME/AppData/Local/Programs/Swift/Toolchains/6.4.3+Asserts/usr/bin:$PATH"
export PATH="/c/xampp/mysql/bin:$PATH"
# export PATH="$HOME/dotfiles/.bin:$PATH"
export PATH="$HOME/AppData/Local/Pub/Cache/bin:$PATH"
export PATH="$HOME/scoop/shims:$HOME/scoop/apps/nodejs-lts/current:$PATH"
export PATH="$HOME/.config/herd-lite/bin/:$PATH"
if [[ "$OS" != "Windows_NT" ]]; then
  # Android directories
  export ANDROID_HOME=$HOME/Android/Sdk
  export PATH=$PATH:$ANDROID_HOME/emulator
  export PATH=$PATH:$ANDROID_HOME/tools
  export PATH=$PATH:$ANDROID_HOME/tools/bin
  export PATH=$PATH:$ANDROID_HOME/platform-tools
  # export PATH=$PATH:$HOME/.emacs.d/bin/
fi

# eza
export LS_COLORS="*.xyz=37;41:*.ts=31"
export EZA_COLORS="da=36"

# bat
export BAT_THEME="TwoDark"
