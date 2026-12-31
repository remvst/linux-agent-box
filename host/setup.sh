#!/usr/bin/env bash
# Runs on the Mac host. Sets up the claude-box Multipass VM, injects the SSH
# key, and writes the ~/.ssh/config block. Safe to re-run.
set -euo pipefail

VM_NAME="${VM_NAME:-claude-box}"
CPUS="${CPUS:-4}"
MEMORY="${MEMORY:-8G}"
DISK="${DISK:-30G}"

# ---------------------------------------------------------------------------
# 1. Multipass
# ---------------------------------------------------------------------------
if ! command -v multipass &>/dev/null; then
  echo "Installing Multipass..."
  brew install --cask multipass
fi

# Create VM only if it doesn't exist yet
if ! multipass list --format csv | grep -q "^${VM_NAME},"; then
  echo "Launching VM '${VM_NAME}'..."
  multipass launch --name "${VM_NAME}" --cpus "${CPUS}" --memory "${MEMORY}" --disk "${DISK}"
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
KEY_FILE="${KEY_FILE:-$HOME/.ssh/id_ed25519}"
if [[ ! -f "$KEY_FILE" ]]; then
  echo "Generating SSH key at ${KEY_FILE}..."
  ssh-keygen -t ed25519 -f "$KEY_FILE" -N ""
fi
PUB_KEY="$(cat "${KEY_FILE}.pub")"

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

MARKER="Host ${VM_NAME}"
if ! grep -q "^${MARKER}$" "$SSH_CONFIG"; then
  echo "Adding '${VM_NAME}' block to ${SSH_CONFIG}..."
  cat >> "$SSH_CONFIG" <<EOF

Host ${VM_NAME}
  HostName ${VM_IP}
  User ubuntu
  IdentityFile ${KEY_FILE}
  LocalForward 3773 127.0.0.1:3773
  LocalForward 5173 127.0.0.1:5173
  LocalForward 4173 127.0.0.1:4173
  LocalForward 8080 127.0.0.1:8080
EOF
else
  # Update the HostName in case the IP changed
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
echo "  ssh ${VM_NAME} 'bash -s' < vm/setup.sh"
