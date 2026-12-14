#!/bin/bash

# Colored output for readability
info() { echo -e "\033[1;34m[INFO]\033[0m $*"; }
success() { echo -e "\033[1;32m[SUCCESS]\033[0m $*"; }
error() { echo -e "\033[1;31m[ERROR]\033[0m $*" >&2; }

jump_to_git_root() {
  local root_dir current_dir parent_dir

  root_dir="$(git rev-parse --show-toplevel 2>/dev/null)"
  if [[ -z "$root_dir" ]]; then
    print -u2 'Not a Git repo!'
    return 0
  fi

  # Use `pwd -P` on Unix/macOS (or `pwd -W` only if running under Cygwin/MSYS)
  current_dir="$(pwd -P)"

  if [[ "$current_dir" == "$root_dir" ]]; then
    parent_dir="${current_dir:h}"
    if ! root_dir="$(git -C "$parent_dir" rev-parse --show-toplevel 2>/dev/null)"; then
      echo "Already at Git repo root."
      return 0
    fi
  fi

  # `cd` in zsh automatically sets OLDPWD and supports `cd -`
  echo "Git repo root: $root_dir"
  cd "$root_dir" || return 1
}

y() {
  local tmp cwd
  tmp="$(mktemp -t "yazi-cwd.XXXXXX")" || return 1

  yazi "$@" --cwd-file="$tmp"
  if [[ -s "$tmp" ]]; then
    IFS= read -r -d '' cwd <"$tmp" || true
    if [[ -n "$cwd" && "$cwd" != "$PWD" ]]; then
      builtin cd -- "$cwd" || {
        rm -f -- "$tmp"
        return 1
      }
    fi
  fi

  rm -f -- "$tmp"
}

qrcode() {
  local input
  if (( $# > 0 )); then
    input="$*"
  elif [[ ! -t 0 ]]; then
    input="$(cat)"
  else
    print -u2 "Usage: qrcode <text or URL>"
    return 1
  fi

  qrencode -t ANSI256 "$input"
}

typeset -g _OPEN_OS="$OSTYPE"

open() {
  case "$_OPEN_OS" in
    darwin*)              command open "$@" ;;
    linux*)               xdg-open "$@" >/dev/null 2>&1 &! ;;
    cygwin*|mingw*|msys*) cmd //c start "" "$@" ;;
    *)
      print -u2 "Unsupported OS"
      return 1
      ;;
  esac
}

ghclone() {
  local limit="${1:-200}"
  local out key picked repo

  out="$(
    gh repo list --limit "$limit" \
      --json nameWithOwner,isPrivate,description,updatedAt \
      --jq '.[] | [
        .nameWithOwner,
        (if .isPrivate then "Private" else "Public" end),
        (.description // "No description" | gsub("[\t\r\n]+"; " ")),
        (.updatedAt | fromdateiso8601 | strflocaltime("%b %d, %Y at %I:%M %p"))
      ] | @tsv' \
      | fzf --delimiter=$'\t' \
            --with-nth=1 \
            --expect=ctrl-o \
            --header='Enter: clone | Ctrl-O: open in browser' \
            --prompt="Repo> " \
            --height=55% \
            --reverse \
            --preview '
              r={1}
              v={2}
              d={3}
              u={4}
              c_bold="\033[1;36m"
              c_dim="\033[90m"
              c_pub="\033[1;32m"
              c_priv="\033[1;33m"
              c_date="\033[0;35m"
              c_reset="\033[0m"
              if [ "$v" = "Private" ]; then vc="$c_priv"; else vc="$c_pub"; fi
              printf "%bRepository:%b   %b%s%b\n" "$c_dim" "$c_reset" "$c_bold" "$r" "$c_reset"
              printf "%bVisibility:%b   %b%s%b\n" "$c_dim" "$c_reset" "$vc" "$v" "$c_reset"
              printf "%bLast Updated:%b %b%s%b\n\n" "$c_dim" "$c_reset" "$c_date" "$u" "$c_reset"
              printf "%bDescription:%b\n%s\n" "$c_dim" "$c_reset" "$d"
            ' \
            --preview-window='right:55%:wrap'
  )" || return 0

  key="$(printf '%s\n' "$out" | sed -n '1p')"
  picked="$(printf '%s\n' "$out" | sed -n '2p')"
  repo="$(printf '%s\n' "$picked" | awk -F'\t' '{print $1}')"

  [[ -z "$repo" ]] && return 0

  if [[ "$key" == "ctrl-o" ]]; then
    gh browse -R "$repo"
  else
    gh repo clone "$repo"
  fi
}
