#!/usr/bin/env bash
# Runs on the Mac host. Sets up the Multipass VM, injects the SSH key, and
# writes the ~/.ssh/config block. Safe to re-run.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config.sh
source "${REPO_ROOT}/config.sh"

# ---------------------------------------------------------------------------
# 1. Multipass
# ---------------------------------------------------------------------------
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

# ---------------------------------------------------------------------------
# 2. SSH key
# ---------------------------------------------------------------------------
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

# ---------------------------------------------------------------------------
# 3. Known hosts + ~/.ssh/config
# ---------------------------------------------------------------------------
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

# ---------------------------------------------------------------------------
# 4. Verify
# ---------------------------------------------------------------------------
echo "Verifying SSH access..."
ssh -o BatchMode=yes "${VM_NAME}" "echo 'SSH OK'"

echo ""
echo "Host setup complete. Next: run vm/setup.sh inside the VM, then follow docs/auth.md."
echo "  cat config.sh vm/setup.sh | ssh ${VM_NAME} bash"
