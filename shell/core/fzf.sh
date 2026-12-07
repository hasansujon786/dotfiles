# ------------------------------------------------
# -- Custom fzf funtions -------------------------
# ------------------------------------------------
# fd --type f --hidden --exclude .git | fzf | xargs nvim

__fzf_z__() {
  [ $# -gt 0 ] && z "$*" && return
  local cmd dir
  cmd="zoxide query -i -- $1"
  dir=$(eval "$cmd") && printf 'cd -- %q' "$dir"
}

__fzf_z_plus__() {
  local keybind dir line first=""
  local -a files
  {
    IFS= read -r keybind || return
    while IFS= read -r line; do
      if [ -z "$first" ]; then first="$line"; fi
      files+=("$line")
    done
  } < <(zoxide query -l | fzf --query="$1" --exit-0 --expect=ctrl-o,ctrl-y,ctrl-e --border-label='Zoxide')

  # Exit if no files are selected
  if [[ "${#files[@]}" -lt 1 ]]; then
    return
  fi
  dir="$first"

  if [[ "$keybind" == "ctrl-o" ]]; then
    printf 'cd -- %q && nvim' "$dir"
  elif [[ "$keybind" == "ctrl-y" ]]; then
    printf 'cd -- %q && yazi' "$dir"
  elif [[ "$keybind" == "ctrl-e" ]]; then
    printf 'explorer %q' "$dir"
  # elif [[ "$keybind" == "alt-o" ]]; then
  #   if [ -f "$dir/package.json" ]; then
  #     term_cmd="wezterm cli spawn --cwd \"$dir\""
  #     id=$(eval "$term_cmd")
  #     echo "yarn dev" | wezterm cli send-text --pane-id "$id"
  #   fi
  #   printf 'cd -- %q && nvim' "$dir"
  #   # wt -w 0 nt -d $dir -p "Bash" C:\\Program Files\\Git\\bin\\bash -c "yarn start"
  #   # cd $dir && nvim
  else
    printf 'cd -- %q' "$dir"
  fi
}

# Force kill selected tasks
fk() {
  local selected
  selected=$(tasklist | sed '1,3d' |
    fzf -m --header="Image Name                     PID Session Name        Session#    Mem Usage" --border-label="taskkill" |
    awk '{print $1}')

  if [ "$selected" != "" ]; then
    echo "$selected" | xargs taskkill //F //IM
  fi
}

# Search fiels in cwd & open nvim, yazi, explorer & more.
# default : Open each file with default app.
# ctrl-o  : Open each file with default app.
# ctrl-y  : Open yazi & focus on selected file.
# ctrl-e  : Open explorer & focus on selected file.
# alt-c   : Cd into directory of selected file.
f() {
  local keybind line first_file=""
  local -a files
  {
    IFS= read -r keybind || return
    while IFS= read -r line; do
      if [ -z "$first_file" ]; then first_file="$line"; fi
      files+=("$line")
    done
  } < <(fzf --tac --query="$1" --expect=ctrl-o,alt-c,ctrl-y,ctrl-e)

  # Exit if no files are selected
  if [[ "${#files[@]}" -lt 1 ]]; then
    return
  fi

  # Open text files with nvim if no kemaps are pressed
  if [[ "$keybind" == "ctrl-o" ]] || [ -z "$keybind" ]; then
    local mime_type
    local text_mime_types=("application/json" "application/javascript" "inode/x-empty" "application/xml" "application/x-sql" "application/octet-stream")
    mime_type=$(file --mime-type -b "$first_file")

    if [[ $mime_type == text/* ]] || [[ " ${text_mime_types[*]} " == *" $mime_type "* ]]; then
      ${EDITOR:-nvim} "${files[@]}"
      return
    fi
  fi

  # Cd into selected file directory
  if [[ "$keybind" == "alt-c" ]]; then
    dir=$(dirname "$first_file")
    cd "$dir" || exit && printf 'cd -- %q' "$dir"
  elif [[ "$keybind" == "ctrl-y" ]]; then
    yazi "$first_file"
  elif [[ "$keybind" == "ctrl-e" ]]; then
    local cwd filepath
    cwd=$({ pwd -W 2>/dev/null || pwd; } | tr '/' '\\ ')
    filepath="${cwd}\\${first_file}"
    explorer /select,"$filepath"
  elif [[ "$keybind" == "ctrl-o" ]] || [ -z "$keybind" ]; then
    # Open each file with default app
    if [[ "${#files[@]}" -gt 1 ]]; then
      for cur_file in "${files[@]}"; do
        explorer "$cur_file"
      done
    else
      explorer "$first_file"
    fi
  fi
}

# Search string in cwd & open selected files in Neovim.
fn() {
  local search=""
  if [[ $# -gt 0 ]]; then
    search="$1"
    shift
  fi
  local files
  files=$(rg --color=always --line-number --no-heading --smart-case "$@" "$search" |
    fzf -d':' --ansi --multi \
      --preview "bat -p --color=always {1} --highlight-line {2}" \
      --preview-window "~8,+{2}-5")

  if [[ -z "$files" ]]; then
    echo "No file selected."
    return 1
  fi

  local vsplit_if_multiple=true # or false if you don't want vertical split
  local args=()

  while IFS= read -r line; do
    IFS=':' read -r filepath lineno _ <<<"${line//\\//}"
    if [[ "${#args[@]}" -eq 0 ]]; then
      # Open first file normally
      args+=("$filepath" "-c" "$lineno")
    else
      if [[ $vsplit_if_multiple == true ]]; then
        args+=("-c" "vsplit $filepath" "-c" "$lineno")
      else
        args+=("-c" "e $filepath" "-c" "$lineno")
      fi
    fi
  done <<<"$files"

  # Optionally equalize window sizes and go to first split
  if [[ $vsplit_if_multiple == true ]]; then
    args+=("-c" "wincmd =" "-c" "wincmd t")
  fi

  nvim "${args[@]}"
}

# Search & select files inside ~/my_vault/ and open it in Neovim.
va() {
  cd "$HOME/my_vault" || exit

  local files
  files=$(fd -t f --color=never |
    fzf --multi --ansi \
      --preview 'bat -p --color=always {}' \
      --preview-window '~8,+{2}-5')

  if [[ -z "$files" ]]; then
    echo "No file selected."
    return 1
  fi

  local vsplit_if_multiple=true # or false if you don't want vertical split
  local args=()

  while read -r filepath; do
    if [[ "${#args[@]}" -eq 0 ]]; then
      # Open first file normally
      args+=("$filepath")
    else
      if [[ $vsplit_if_multiple == true ]]; then
        args+=("-c" "vsplit $filepath")
      else
        args+=("-c" "e $filepath")
      fi
    fi
  done <<<"$files"

  # Optionally equalize window sizes and go to first split
  if [[ $vsplit_if_multiple == true ]]; then
    args+=("-c" "wincmd =" "-c" "wincmd t")
  fi

  args+=("-c" "normal! zv")

  nvim "${args[@]}"
}

b() {
  local file="$HOME/dotfiles/links.json"
  [[ ! -f "$file" ]] && {
    echo "File $file not found!"
    return 1
  }

  # Prepare fzf list: show title, keep URL
  local selected
  selected=$(jq -r '.[] | [.title, .url] | @tsv' "$file" |
    fzf --multi --ansi --prompt="Select links: " --delimiter='\t' | cut -f2)

  [[ -z "$selected" ]] && return

  while IFS= read -r url; do
    start "" "$url"
  done <<<"$selected"
}

bv() {
  # bookmarks_path="c/AppData\Local\BraveSoftware\Brave-Browser\User Data\Default\Bookmarks"
  bookmarks_path="$HOME/AppData/Local/BraveSoftware/Brave-Browser/User Data/Default/Bookmarks"

  jq_script="
  def ancestors: while(. | length >= 2; del(.[-1,-2]));
  . as \$in | paths(.url?) as \$key | \$in | getpath(\$key) | {name,url, path: [\$key[0:-2] | ancestors as \$a | \$in | getpath(\$a) | .name?] | reverse | join(\"/\") } | .path + \"/\" + .name + \"\t\" + .url"

  jq -r "$jq_script" <"$bookmarks_path" |
    sed -E $'s/(.*)\t(.*)/\\1\t\x1b[36m\\2\x1b[m/g' |
    fzf --ansi |
    cut -d$'\t' -f2 |
    xargs start
}

emo() {
  fzf </c/Users/hasan/dotfiles/bash/emojis.txt | sed 's/ .*//'
}

eml() {
  local emulator_bin avd

  case "$OSTYPE" in
  darwin*)
    emulator_bin="$HOME/Library/Android/sdk/emulator/emulator"
    ;;
  linux*)
    emulator_bin="$HOME/Android/Sdk/emulator/emulator"
    ;;
  msys* | cygwin* | win32*)
    emulator_bin="$LOCALAPPDATA/Android/Sdk/emulator/emulator.exe"
    ;;
  *)
    echo "Unsupported OS: $OSTYPE"
    return 1
    ;;
  esac

  [[ -x "$emulator_bin" ]] || {
    echo "Android emulator not found:"
    echo "  $emulator_bin"
    return 1
  }

  avd=$(
    "$emulator_bin" -list-avds |
      fzf \
        --prompt='AVD > ' \
        --height=40% \
        --layout=reverse \
        --border
  ) || return

  nohup "$emulator_bin" \
    -avd "$avd" \
    -netdelay none \
    -netspeed full \
    >/dev/null 2>&1 &
}

fem() {
  local emulator
  local emulators

  emulators=$(
    flutter emulators |
      awk -F'•' '
        /^Id[[:space:]]/ { next }
        /^[[:space:]]*$/ { next }
        /To run an emulator/ { exit }
        /•/ {
          gsub(/^[[:space:]]+|[[:space:]]+$/, "", $1)
          print $1
        }
      '
  ) || return

  emulator=$(
    printf '%s\n' "$emulators" |
      fzf \
        --prompt='Emulator > ' \
        --height=40% \
        --layout=reverse \
        --border
  ) || return

  flutter emulators --launch "$emulator"
}

re() {
  dir=$(fd --max-depth 2 --search-path "$REPOES" | fzf)
  cd "$dir" || exit
}

scoop-uninstall() {
  local pkgs
  pkgs="$(scoop list | tail -n +5 | fzf --multi --border-label="Scoop Uninstall" | awk '{print $1}')"

  if [[ -z "$pkgs" ]]; then
    echo "No package selected. Aborting."
    return 1
  fi

  echo "Selected packages to uninstall:"
  echo "$pkgs"
  printf 'Scoop: Uninstall the selected packages (y/n)? '
  read -r yn
  case $yn in
  [Yy]*)
    while IFS= read -r pkg; do
      echo "Uninstalling $pkg..."
      scoop uninstall "$pkg"
    done <<<"$pkgs"
    ;;
  [Nn]*) echo "Canceled." ;;
  *) echo "Please answer yes or no." ;;
  esac
}

pastebin() {
  local file result

  file="$(fzf --border-label='Share file with https://0x0.st')"

  if [[ -z "$file" ]]; then
    echo "No file selected."
    return 1
  fi

  # Show selected file
  echo -e "Selected file: \e[1;32m${file}\e[0m"

  # Upload
  result=$(
    curl -A "UploaderScript/1.0" \
      -F "file=@${file}" \
      -F "expires=72" \
      https://0x0.st
  )

  echo "URL: $result"

  # Clipboard based on OS
  case "$OSTYPE" in
  linux*)
    if command -v xclip >/dev/null 2>&1; then
      echo -n "$result" | xclip -selection clipboard
    else
      echo "xclip not found — cannot copy to clipboard."
    fi
    ;;
  darwin*)
    echo -n "$result" | pbcopy
    ;;
  msys* | cygwin* | win32*)
    echo -n "$result" | clip
    ;;
  *)
    echo "Unknown OS — cannot copy automatically."
    ;;
  esac
}

litterbox() {
  local file result

  file=$(
    fd \
      --type f \
      --hidden \
      --follow \
      --exclude .git |
      fzf \
        --prompt='File > ' \
        --border-label=' Upload to Litterbox ' \
        --height=40% \
        --layout=reverse \
        --border
  ) || return

  echo -e "Selected file: \e[1;32m${file}\e[0m"

  result=$(
    curl --silent \
      -F "reqtype=fileupload" \
      -F "time=72h" \
      -F "fileToUpload=@${file}" \
      https://litterbox.catbox.moe/resources/internals/api.php
  )

  # Remove trailing '%' if present
  result="${result%\%}"

  echo "URL: ${result}"

  case "$OSTYPE" in
  linux*)
    if command -v wl-copy >/dev/null 2>&1; then
      printf "%s" "$result" | wl-copy
    elif command -v xclip >/dev/null 2>&1; then
      printf "%s" "$result" | xclip -selection clipboard
    elif command -v xsel >/dev/null 2>&1; then
      printf "%s" "$result" | xsel --clipboard --input
    else
      echo "No clipboard utility found."
    fi
    ;;
  darwin*)
    printf "%s" "$result" | pbcopy
    ;;
  msys* | cygwin* | win32*)
    printf "%s" "$result" | clip
    ;;
  *)
    echo "Unknown OS — cannot copy automatically."
    ;;
  esac

  echo "Copied to clipboard."
}
