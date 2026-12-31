#!/usr/bin/env bash
# Re-syncs the VM IP in ~/.ssh/config after a laptop restart (Multipass can
# assign a new IP when the VM is stopped and started again).
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config.sh
source "${REPO_ROOT}/config.sh"

status=$(multipass list --format csv | awk -F',' -v n="${VM_NAME}" '$1==n{print $2}')
if [[ "$status" != "Running" ]]; then
  echo "Starting VM '${VM_NAME}'..."
  multipass start "${VM_NAME}"
fi

VM_IP=$(multipass info "${VM_NAME}" --format json \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['info']['${VM_NAME}']['ipv4'][0])")
echo "VM IP: ${VM_IP}"

SSH_CONFIG="$HOME/.ssh/config"
if grep -q "^Host ${VM_NAME}$" "$SSH_CONFIG"; then
  sed -i '' "/^Host ${VM_NAME}$/,/^Host /s/^  HostName .*/  HostName ${VM_IP}/" "$SSH_CONFIG"
  echo "Updated HostName in ${SSH_CONFIG}."
else
  echo "No 'Host ${VM_NAME}' block found in ${SSH_CONFIG}. Run host/setup.sh first."
  exit 1
fi

# Refresh known hosts
ssh-keygen -R "${VM_IP}" 2>/dev/null || true
ssh-keyscan -H "${VM_IP}" >> ~/.ssh/known_hosts

echo "Done. Connect with: ssh ${VM_NAME}"
