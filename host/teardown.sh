#!/usr/bin/env bash
# Stops and permanently deletes the VM, then removes its block from
# ~/.ssh/config. Irreversible — prompts for confirmation first.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config.sh
source "${REPO_ROOT}/config.sh"

echo "This will permanently delete VM '${VM_NAME}' and all its data."
read -r -p "Type the VM name to confirm: " confirm
if [[ "$confirm" != "$VM_NAME" ]]; then
  echo "Aborted."
  exit 1
fi

# Stop the drop-folder sync, if installed
if [[ -f "$HOME/Library/LaunchAgents/local.${VM_NAME}.share.plist" ]]; then
  bash "${REPO_ROOT}/host/share.sh" off
fi

# Stop LAN access, if it was ever turned on
if [[ -d "$HOME/.local/state/${VM_NAME}-lan" ]]; then
  echo "Turning off LAN access..."
  bash "${REPO_ROOT}/host/lan.sh" off
fi

# Stop and delete
if multipass list --format csv | grep -q "^${VM_NAME},"; then
  echo "Stopping '${VM_NAME}'..."
  multipass stop "${VM_NAME}" 2>/dev/null || true
  echo "Deleting '${VM_NAME}'..."
  multipass delete "${VM_NAME}"
  multipass purge
  echo "VM deleted."
else
  echo "VM '${VM_NAME}' not found — skipping."
fi

# Remove block from ~/.ssh/config
SSH_CONFIG="$HOME/.ssh/config"
if [[ -f "$SSH_CONFIG" ]] && grep -q "^Host ${VM_NAME}$" "$SSH_CONFIG"; then
  # Delete from "Host <name>" up to (but not including) the next "Host " line or EOF
  sed -i '' "/^Host ${VM_NAME}$/,/^Host /{/^Host ${VM_NAME}$/d; /^Host /!d;}" "$SSH_CONFIG"
  echo "Removed '${VM_NAME}' block from ${SSH_CONFIG}."
fi

echo "Done."
