#!/usr/bin/env bash
# Installs the tooling inside the VM, then any extras. Run by host/setup.sh.
set -euo pipefail

# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

echo "Setting up the VM..."
run_in_vm vm/setup.sh
run_in_vm vm/extras.sh
if [[ -f "${REPO_ROOT}/local/extras.sh" ]]; then
  echo "Running local/extras.sh..."
  run_in_vm local/extras.sh
fi
