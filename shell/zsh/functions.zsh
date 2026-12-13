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
