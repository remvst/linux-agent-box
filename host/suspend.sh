#!/usr/bin/env bash
# Stops the VM (suspends it to disk) without deleting it.
# Resumes with: bash scripts/start.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config.sh
source "${REPO_ROOT}/config.sh"

# Stop the drop-folder sync while the VM is down
if [[ -f "$HOME/Library/LaunchAgents/local.${VM_NAME}.share.plist" ]]; then
  echo "Pausing drop-folder sync..."
  bash "${REPO_ROOT}/host/share.sh" off
fi

# Stop LAN access, if it was ever turned on
if [[ -d "$HOME/.local/state/${VM_NAME}-lan" ]]; then
  echo "Turning off LAN access..."
  bash "${REPO_ROOT}/host/lan.sh" off
fi

status=$(multipass list --format csv | awk -F',' -v n="${VM_NAME}" '$1==n{print $2}')
if [[ "$status" == "Stopped" ]]; then
  echo "VM '${VM_NAME}' is already stopped."
elif multipass list --format csv | grep -q "^${VM_NAME},"; then
  echo "Stopping '${VM_NAME}'..."
  multipass stop "${VM_NAME}"
  echo "VM stopped. RAM has been released."
else
  echo "VM '${VM_NAME}' not found."
  exit 1
fi

echo "To resume:  bash scripts/start.sh"
echo "To re-enable LAN access afterwards:  bash host/lan.sh on"
echo "To re-enable the drop folder afterwards:  bash host/share.sh on"
