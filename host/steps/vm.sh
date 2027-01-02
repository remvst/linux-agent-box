#!/usr/bin/env bash
# Installs Multipass, then creates or starts the VM and waits until it responds.
# Run by host/setup.sh.
set -euo pipefail

# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

if ! command -v multipass &>/dev/null; then
  echo "Installing Multipass..."
  brew install --cask multipass
fi

if ! multipass list --format csv | grep -q "^${VM_NAME},"; then
  echo "Launching VM '${VM_NAME}' (${VM_CPUS} CPUs, ${VM_MEMORY} RAM, ${VM_DISK} disk)..."
  multipass launch --name "${VM_NAME}" --cpus "${VM_CPUS}" --memory "${VM_MEMORY}" --disk "${VM_DISK}"
else
  status=$(multipass list --format csv | awk -F',' -v n="${VM_NAME}" '$1==n{print $2}')
  if [[ "$status" != "Running" ]]; then
    echo "Starting existing VM '${VM_NAME}'..."
    multipass start "${VM_NAME}"
  else
    echo "VM '${VM_NAME}' already running."
  fi
fi

# Resuming from a suspended state (host/suspend.sh) can leave the VM's SSH
# daemon wedged (multipass exec alternates between an auth failure and a
# connection reset). If it doesn't come up, a force-stop + fresh start clears it.
if ! wait_for_vm_exec; then
  echo "VM is unresponsive; forcing a clean restart..."
  multipass stop --force "${VM_NAME}"
  multipass start "${VM_NAME}"
  wait_for_vm_exec || { echo "VM still unresponsive after restart." >&2; exit 1; }
fi
