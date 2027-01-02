#!/usr/bin/env bash
# Re-syncs the VM's IP and forwarded ports in ~/.ssh/config after a laptop restart
# (Multipass can assign a new IP when the VM is stopped and started again).
set -euo pipefail

# shellcheck source=../host/lib.sh
source "$(dirname "$0")/../host/lib.sh"

status=$(multipass list --format csv | awk -F',' -v n="${VM_NAME}" '$1==n{print $2}')
if [[ "$status" != "Running" ]]; then
  echo "Starting VM '${VM_NAME}'..."
  multipass start "${VM_NAME}"
fi

if ! grep -q "^Host ${VM_NAME}$" "$HOME/.ssh/config"; then
  echo "No 'Host ${VM_NAME}' block found in ~/.ssh/config. Run host/setup.sh first." >&2
  exit 1
fi
sync_ssh_config

echo "Done. Connect with: ssh ${VM_NAME}"
