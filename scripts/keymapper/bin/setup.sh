#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

for bin in "$SCRIPT_DIR"/*; do
  name="$(basename "$bin")"
  [ "$name" = "setup.sh" ] && continue
  [[ "$name" == *.bak ]] && continue
  [ -f "$bin" ] || continue
  sudo ln -sfnT "$bin" "/usr/local/bin/$name"
done
