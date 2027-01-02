#!/usr/bin/env bash
# Sets up SSH access to the VM: key, known hosts and ~/.ssh/config. Run by
# host/setup.sh.
set -euo pipefail

# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

if [[ ! -f "$SSH_KEY" ]]; then
  echo "Generating SSH key at ${SSH_KEY}..."
  ssh-keygen -t ed25519 -f "$SSH_KEY" -N ""
fi
PUB_KEY="$(cat "${SSH_KEY}.pub")"

echo "Injecting public key into VM..."
multipass exec "${VM_NAME}" -- bash -lc "
  mkdir -p ~/.ssh && chmod 700 ~/.ssh
  touch ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys
  grep -qxF '${PUB_KEY}' ~/.ssh/authorized_keys \
    || printf '%s\n' '${PUB_KEY}' >> ~/.ssh/authorized_keys
"

SSH_CONFIG="$HOME/.ssh/config"
touch "$SSH_CONFIG" && chmod 600 "$SSH_CONFIG"
if ! grep -q "^Host ${VM_NAME}$" "$SSH_CONFIG"; then
  echo "Adding '${VM_NAME}' block to ${SSH_CONFIG}..."
  printf '\nHost %s\n  User ubuntu\n  IdentityFile %s\n' "${VM_NAME}" "${SSH_KEY}" >> "$SSH_CONFIG"
fi
sync_ssh_config

echo "Verifying SSH access..."
ssh -o BatchMode=yes "${VM_NAME}" "echo 'SSH OK'"
