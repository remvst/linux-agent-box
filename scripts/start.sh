#!/usr/bin/env bash
# Daily-driver start script: brings up the VM, syncs the IP, then SSHs in
# (which also re-establishes the port forwards).
set -euo pipefail

VM_NAME="${VM_NAME:-claude-box}"

echo "Starting ${VM_NAME}..."
bash "$(dirname "$0")/update-ip.sh"

echo "Connecting (Ctrl-C to stay on host with ports still forwarded)..."
ssh "${VM_NAME}"
