#!/usr/bin/env bash
# Daily-driver start script: brings up the VM, syncs the IP, then SSHs in
# (which also re-establishes the port forwards).
set -euo pipefail

# shellcheck source=../host/lib.sh
source "$(dirname "$0")/../host/lib.sh"

echo "Starting ${VM_NAME}..."
bash "${REPO_ROOT}/scripts/update-ip.sh"

echo "Connecting (Ctrl-C to stay on host with ports still forwarded)..."
ssh "${VM_NAME}"
