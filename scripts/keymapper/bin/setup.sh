#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# neru-toggle-rgrid
for bin in focus-app log-window; do
  sudo ln -sfnT "$SCRIPT_DIR/$bin" "/usr/local/bin/$bin"
done
