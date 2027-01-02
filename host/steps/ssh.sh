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

VM_IP=$(multipass info "${VM_NAME}" --format json \
  | python3 -c "import sys,json; print(json.load(sys.stdin)['info']['${VM_NAME}']['ipv4'][0])")
echo "VM IP: ${VM_IP}"

ssh-keygen -R "${VM_IP}" 2>/dev/null || true
ssh-keyscan -H "${VM_IP}" >> ~/.ssh/known_hosts

SSH_CONFIG="$HOME/.ssh/config"
touch "$SSH_CONFIG" && chmod 600 "$SSH_CONFIG"

# Build LocalForward lines from FORWARDED_PORTS
FORWARD_LINES=""
for port in $FORWARDED_PORTS; do
  FORWARD_LINES+="  LocalForward ${VM_IP}:${port} 127.0.0.1:${port}"$'\n'
done

if ! grep -q "^Host ${VM_NAME}$" "$SSH_CONFIG"; then
  echo "Adding '${VM_NAME}' block to ${SSH_CONFIG}..."
  printf '\nHost %s\n  HostName %s\n  User ubuntu\n  IdentityFile %s\n%s' \
    "${VM_NAME}" "${VM_IP}" "${SSH_KEY}" "${FORWARD_LINES}" >> "$SSH_CONFIG"
else
  sed -i '' "/^Host ${VM_NAME}$/,/^Host /s/^  HostName .*/  HostName ${VM_IP}/" "$SSH_CONFIG"
  echo "Updated HostName to ${VM_IP} in ${SSH_CONFIG}."
fi

echo "Verifying SSH access..."
ssh -o BatchMode=yes "${VM_NAME}" "echo 'SSH OK'"
