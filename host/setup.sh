#!/usr/bin/env bash
# Runs on the Mac host. Sets up everything: the Multipass VM, SSH access, the
# tooling inside the VM, agent instructions, the drop folder and git repos. Safe
# to re-run; do so after pulling or editing this repo to apply the changes.
#
# Each step is a script in host/steps/. Once the VM is set up, they can also be
# run on their own, e.g. bash host/steps/instructions.sh
set -euo pipefail

# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"

step() {
  bash "${REPO_ROOT}/host/steps/$1.sh"
}

step vm
step resize
step ssh
step tooling
step instructions

# Drop folder
if [[ "$SHARE_ENABLED" == "true" ]]; then
  bash "${REPO_ROOT}/host/share.sh" on
else
  bash "${REPO_ROOT}/host/share.sh" off
fi

# Git repos
#
# Last, so that a repo that can't be cloned doesn't hold up anything else.
# Expected on a new VM with private repos, as gh isn't authenticated yet.
echo "Setting up git repos..."
if ! run_in_vm vm/repos.sh; then
  echo "" >&2
  echo "Everything is set up except the git repos (see above)." >&2
  echo "If this is a new VM, follow docs/auth.md to authenticate, then re-run this script." >&2
  exit 1
fi

echo ""
echo "Setup complete. If this is a new VM, follow docs/auth.md to authenticate."
