#!/usr/bin/env bash
# Optional extra packages. Edit the lists below, then run on the Mac:
#   bash host/setup.sh
set -euo pipefail

# ---------------------------------------------------------------------------
# apt packages
# Uncomment or add whatever you need.
# ---------------------------------------------------------------------------
APT_PACKAGES=(
  # ffmpeg        # audio/video processing
  # jq            # JSON CLI
  # ripgrep       # fast grep
  # fd-find       # fast find (binary: fdfind)
  # sqlite3
  # postgresql-client
  # redis-tools
  # python3-pip
)

if [[ ${#APT_PACKAGES[@]} -gt 0 ]]; then
  echo "Installing apt packages: ${APT_PACKAGES[*]}..."
  sudo apt-get update -qq
  sudo apt-get install -y "${APT_PACKAGES[@]}"
fi

# ---------------------------------------------------------------------------
# Global npm packages
# Uncomment or add whatever you need.
# ---------------------------------------------------------------------------
NPM_GLOBALS=(
  # typescript
  # tsx
  # prettier
)

if [[ ${#NPM_GLOBALS[@]} -gt 0 ]]; then
  echo "Installing global npm packages: ${NPM_GLOBALS[*]}..."
  sudo npm install -g "${NPM_GLOBALS[@]}"
fi

echo "Extras done."
