#!/usr/bin/env bash
# Runs inside the VM. Installs the packages listed in APT_PACKAGES and NPM_GLOBALS
# (set them in local/config.sh). Run by host/setup.sh, which prepends the settings.
set -euo pipefail

if [[ ${#APT_PACKAGES[@]} -gt 0 ]]; then
  echo "Installing apt packages: ${APT_PACKAGES[*]}..."
  sudo apt-get update -qq
  sudo apt-get install -y "${APT_PACKAGES[@]}"
fi

if [[ ${#NPM_GLOBALS[@]} -gt 0 ]]; then
  echo "Installing global npm packages: ${NPM_GLOBALS[*]}..."
  sudo npm install -g "${NPM_GLOBALS[@]}"
fi

echo "Extras done."
