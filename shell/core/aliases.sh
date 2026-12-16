# Yarn
alias yup='yarn upgrade-interactive --latest'
alias ycc='yarn cache clean'
alias yan='yarn android'
alias ys='yarn start'
alias yd='yarn dev'
alias zo='zi && sc'
alias sc='~/dotfiles/scripts/sc.sh'
# npm
alias no="NODE_OPTIONS='--inspect'"
alias nri='node --inspect '
alias ns='npm start'
alias nsc="npm start --reset-cache"
alias nd='npm run dev'
alias ncc='npm cache clean --force'
alias esint='npm init @eslint/config'
# expo
alias esc='npx expo start --clear'
# tsc
alias tsw='tsc -w'
alias tsi='tsc --init'

# Vim
alias v.='nvim .'
alias vi='zi && nvim'
alias ni='zi && nvim'
alias vim=nvim
alias v=nvim
alias lv=vl
alias vl='nvim -c "normal '\''0"'
alias vll='nvim -c "Persisted load"'
alias vst='nvim --startuptime startup.log -c exit && tail -100 startup.log'
alias cd.='cd ~/dotfiles && nvim'
alias nvr='nvim --listen "127.0.0.1:6666"'
alias ch='start chrome --restore-last-session --remote-debugging-port=9222' # --args
# alias ch='/c/Program\ Files/Google/Chrome/Application/chrome.exe --restore-last-session --remote-debugging-port=9222'

# Tmux
alias t="tmux new -As pasta"
alias tt="tmux new -s "
alias ta="tmux attach"
# alias tmux="env TERM=xterm-256color tmux"

# Windows Terminal
# alias wt="c:\\\Program\ Files\\\WindowsApps\\\Microsoft.WindowsTerminal_1.11.3471.0_x64__8wekyb3d8bbwe\\\wt.exe"
alias wtt='wt -w 0 nt -d .'
alias dx='pwsh -Command dxdiag'
alias su='subl'
alias sub='subl'
alias bin='start shell:RecycleBinFolder'

# Android
alias gdc='./gradlew clean'
alias gdbr='./gradlew bundleRelease'
alias gdar='./gradlew assembleRelease'
alias gdad='./gradlew assembleDebug'
alias emd='~/AppData/Local/Android/Sdk/emulator/emulator -avd default_device -netdelay none -netspeed full'

# React native
alias rndoc='npx @react-native-community/cli doctor'

# Flutter
alias ff='fvm flutter'
alias flr='flutter run'
alias flrp='flutter run -d "$MY_PHONE_IP"'
alias fll='flutter clean'
alias flc='flutter create'
alias flcs='flutter create -t skeleton'
alias fob='cd build/app/outputs/flutter-apk && explorer .'
alias dp='dart pub'
alias dpum='dart pub upgrade --major-versions'
alias drbb='dart run build_runner build --delete-conflicting-outputs'
alias fgg='dart run flutter_gen:flutter_gen_command'

# Golang
alias gmi='go mod init github.com/hasansujon786/'

#adb
alias adk='adb kill-server'
alias add='adb devices'
alias adu='adb uninstall'
alias ada='adb disconnect'
alias adlp='adb shell pm list packages' # adb shell pm list packages -f -3

alias adi='~/dotfiles/scripts/adb_install.sh'
alias acc='~/dotfiles/scripts/ld.sh "adb connect"'
alias acd='~/dotfiles/scripts/ld.sh "adb disconnect"'
alias arr='~/dotfiles/scripts/adb_wifi.sh'
alias scc='~/dotfiles/scripts/ld.sh "scrcpy -b 2M -s"'
alias scr='scrcpy -d'

# handy short cuts #
alias bashrc="vim ~/dotfiles/bash/.bashrc"
alias cat='bat --plain --wrap character'
alias keyp='C:/Users/hasan/dotfiles/scripts/keypirinha.sh'
alias -- -='cd -' # map -
alias ..='cd ..'
alias cs='cd'
# alias re='cd /e/repoes'
alias to='touch'
alias mk='mkdir -p'
mm() { mkdir -p "$@" && cd "$@" || exit; }
alias x='exit'
alias e='z'
alias ag='antigravity-ide'
# alias cl='clear && pwd && ls'
# alias c='clear'
alias live='live-server'
alias h='history'
alias wh='which'
alias o='open'
alias ex='explorer'
alias dus='du -h --max-depth=1 --exclude=node_modules* | sort -rh'
alias dua='du -s * --exclude=node_modules* | sort -rn | cut -f2- | xargs -d "\n" du -sh'
alias dul='du -h -x --exclude=node_modules* -s -- *  | sort -r -h | head -20'
alias df='df -h'
alias lf='lfcd'
# Copy the PWD to the Clipboard
alias cpd="pwd | tr -d '\n' | clip && echo 'pwd copied to clipboard'"
# alias cpwd="pwd | tr -d '\n' | pbcopy && echo 'pwd copied to clipboard'"
alias dbgya='YAZI_LOG=debug yazi'
alias kan='~/dotfiles/scripts/restart-kanata.sh'
alias kanc='kanata-cmd.exe --cfg ~/dotfiles/scripts/kanata/kanata.kbd'
alias ahk='powershell -File ~/dotfiles/scripts/ahk/run.ps1'
alias ths='thide show'
alias thh='thide hide'

# git
alias ggpusht='git push origin $(git_current_branch) --tags'
alias ggpushf='git push origin $(git_current_branch) --force'
alias ggpushtf='git push origin $(git_current_branch) --tags --force'
alias ggpushft='git push origin $(git_current_branch) --tags --force'
alias ggpull='git pull --rebase origin $(git_current_branch)'
alias ggpp='git pull --rebase origin $(git_current_branch) && git push origin $(git_current_branch)'
alias gg='git graph'
alias gstp='git stash push -m'
alias grget='git remote get-url origin'
alias gpr='hub pull-request'
alias gci='hub issue create'
alias gm2m='git branch -m master main'
alias gpup='git push --set-upstream origin main'
alias gar='~/dotfiles/scripts/git_archive_project.sh'

alias -- --=jump_to_git_root # map --
alias g='git'
alias gcm='git commit -m'
alias gcam='git commit -am'
# alias gs='git show'
alias gd='git diff'
alias gt='git tag'
alias gst='git status'
alias gupd='git update'
alias gcl='git clone --recurse-submodules'
alias gb='git branch --sort=-committerdate | fzf --border-label="Checkout Recent Branch" --preview "git diff {1} --color=always" | xargs git checkout'
alias gbn='git checkout -b' # create & switch branch
alias gck='git checkout'    # switch brnch
alias grm='git rm --cached'
# Use --soft if you want to keep your changes
# Use --hard if you don't care about keeping the changes you made
alias gr='git reset'         # unstage files (Use --hard/--soft)
alias grh='git reset HEAD~1' # (Use --hard/--soft)
alias grvh='git revert HEAD' # Undo a public commit
alias gcrh='git clean --force && git reset --hard'
alias grlc='git reset --soft HEAD^'
alias glg='git log --oneline --decorate --graph'
alias gme='git merge'
alias gms='git merge --squash'
alias grbi='git rebase --interactive main'
alias lg='lazygit'
alias gdsafe='pwd | xargs git config --global --add safe.directory'

# kill port
alias fit='tasklist | findstr'     # search string
alias fip='netstat -ano | findstr' # search string
alias tk='taskkill //F //IM'
alias tkp='taskkill //PID'
alias tkv='taskkill //F //IM "java.exe"'

# alias ls='ls --color=auto' # Colorize the ls output
# alias ll='ls -la --color=auto' # Use a long listing format
# alias lsa='ls -a --color=auto' # Show all files
# alias ls.='ls -d .* --color=auto' # Show only hidden files
# alias ls='eza'                          # Colorize the ls output
# alias ll='eza -lah --sort type --icons' # Use a long listing format
# alias tree='eza --tree'                 # Use a long listing format
alias ls='nls --group-directories-first'
alias ll='nls -lg --group-directories-first'

# handy date shortcuts #
alias now='date +"%T"'
alias nowdate='date +"%d-%m-%Y"'

## Colorize the grep command output for ease of use (good for log files)##
alias grep='grep --color=auto'
alias egrep='egrep --color=auto'
alias fgrep='fgrep --color=auto'

# unix
alias le='less -j4'
alias chm='chmod +x'
alias cpr='cp -r'
alias rr='rm -rfI'
alias th='gio trash'
alias mn='mv -vn'
alias txf='tar -xf'
alias uz='unzip'
alias uzl='unzip -l'
alias fin='find . -name "*.'
alias h='hash -rf'
alias sz='source ~/.zshrc'
alias sb='source ~/.bashrc'
alias hx='hexdump -C'
alias k9='kill -9'
alias k15='kill -s 15'
alias w1='watch -n 1'
alias sci='scoop install'
alias scu='scoop-uninstall'
alias nki='keymapperctl --next-key-info'

# pacman aliases
alias paci='sudo pacman -S'
alias pacu='sudo pacman -Syu'
alias pacr='sudo pacman -Rns'
alias pacfi='pacman -Ss'
alias paccn='sudo pacman -Sc'
# yay aliases
alias yayi='yay -S'
alias yayu='yay'
alias yayr='yay -Rns'
alias yayfi='yay -Ss'
alias yaycn='yay -Yc && yay -Sc'
