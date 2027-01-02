#!/usr/bin/env bash
# Runs on the Mac host. Sets up everything: the Multipass VM, SSH access, the
# tooling inside the VM, agent instructions, the drop folder and git repos. Safe
# to re-run; do so after pulling or editing this repo to apply the changes.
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

# Resuming from a suspended state (host/suspend.sh) can leave the VM's SSH
# daemon wedged (multipass exec alternates between an auth failure and a
# connection reset). Wait for it to come up; if it doesn't, a force-stop +
# fresh start clears it.
wait_for_vm_exec() {
  local tries=0
  until multipass exec "${VM_NAME}" -- true &>/dev/null; do
    tries=$((tries + 1))
    if (( tries >= 15 )); then
      return 1
    fi
    sleep 4
  done
}

if ! wait_for_vm_exec; then
  echo "VM is unresponsive; forcing a clean restart..."
  multipass stop --force "${VM_NAME}"
  multipass start "${VM_NAME}"
  wait_for_vm_exec || { echo "VM still unresponsive after restart." >&2; exit 1; }
fi

# ---------------------------------------------------------------------------
# Resize an existing VM whose resources differ from the config
#
# Multipass only changes a stopped VM, so this asks before restarting it. Disks
# can't shrink. Skipped when there's no terminal to ask in.
# ---------------------------------------------------------------------------

# Converts a Multipass size (8G, 8.0GiB, 512MB, plain bytes...) to whole MiB.
# Fails if it isn't one.
to_mib() {
  printf '%s\n' "$1" | LC_ALL=C awk '{
    s = toupper($0); gsub(/[ \t]/, "", s); sub(/,/, ".", s)
    if (s !~ /^[0-9]+(\.[0-9]+)?([KMG]I?)?B?$/) exit 1
    f = 1 / 1048576
    if (s ~ /K/) f = 1 / 1024
    if (s ~ /M/) f = 1
    if (s ~ /G/) f = 1024
    printf "%d\n", (s + 0) * f + 0.5
  }'
}

resize_vm() {
  local key="local.${VM_NAME}" cpus memory disk
  if ! cpus=$(multipass get "${key}.cpus") \
    || ! memory=$(multipass get "${key}.memory") \
    || ! disk=$(multipass get "${key}.disk"); then
    echo "Couldn't read the VM's size; leaving it as is." >&2
    return 0
  fi

  local memory_now memory_want disk_now disk_want
  if ! memory_now=$(to_mib "$memory") || ! memory_want=$(to_mib "$VM_MEMORY") \
    || ! disk_now=$(to_mib "$disk") || ! disk_want=$(to_mib "$VM_DISK"); then
    echo "Couldn't compare the VM's size with VM_MEMORY=${VM_MEMORY} and VM_DISK=${VM_DISK}; leaving it as is." >&2
    return 0
  fi

  # Multipass rounds the sizes it prints to 0.1 GiB, so ignore smaller differences.
  local tolerance=52 changes=() diff
  if [[ "$cpus" != "$VM_CPUS" ]]; then
    echo "CPUs: ${cpus} -> ${VM_CPUS}"
    changes+=("cpus=${VM_CPUS}")
  fi
  diff=$((memory_want - memory_now))
  if (( diff > tolerance || diff < -tolerance )); then
    echo "Memory: ${memory} -> ${VM_MEMORY}"
    changes+=("memory=${VM_MEMORY}")
  fi
  diff=$((disk_want - disk_now))
  if (( diff > tolerance )); then
    echo "Disk: ${disk} -> ${VM_DISK} (can't be undone: disks can't shrink)"
    changes+=("disk=${VM_DISK}")
  elif (( diff < -tolerance )); then
    echo "Keeping the ${disk} disk: it can't be shrunk to VM_DISK=${VM_DISK}." >&2
  fi
  if (( ${#changes[@]} == 0 )); then return 0; fi

  if [[ ! -t 0 ]]; then
    echo "The VM's size differs from your config. Run this script in a terminal to resize it." >&2
    return 0
  fi
  local answer=""
  read -r -p "Restart '${VM_NAME}' to resize it? This ends everything running in it. [y/N] " answer || true
  if [[ "$answer" != [yY] && "$answer" != [yY][eE][sS] ]]; then
    echo "Keeping the current size."
    return 0
  fi

  local change failed=false
  multipass stop "${VM_NAME}"
  for change in "${changes[@]}"; do
    multipass set "${key}.${change}" || failed=true
  done
  # Start it again even if a change was rejected
  multipass start "${VM_NAME}"
  wait_for_vm_exec || { echo "VM unresponsive after resizing." >&2; exit 1; }
  if [[ "$failed" == true ]]; then
    echo "Some changes couldn't be applied (see above)." >&2
    exit 1
  fi
  echo "VM resized."
}

resize_vm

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


# Used for everything below. ClearAllForwardings avoids clashing with the ports
# held by an open interactive session.
vm_ssh() {
  ssh -o BatchMode=yes -o ClearAllForwardings=yes "${VM_NAME}" "$@"
}

# Prints the settings that scripts in the VM can use, as bash assignments with
# overrides already applied. Settings holding Mac paths are left out.
vm_config() {
  local var
  for var in VM_NAME SWAP_SIZE FORWARDED_PORTS SHARE_VM_DIR; do
    printf 'export %s=%q\n' "$var" "${!var}"
  done
  # Lengths are checked because bash 3.2 rejects expanding empty arrays (set -u)
  echo "GIT_REPOS=() APT_PACKAGES=() NPM_GLOBALS=()"
  if (( ${#GIT_REPOS[@]} )); then printf 'GIT_REPOS+=(%q)\n' "${GIT_REPOS[@]}"; fi
  if (( ${#APT_PACKAGES[@]} )); then printf 'APT_PACKAGES+=(%q)\n' "${APT_PACKAGES[@]}"; fi
  if (( ${#NPM_GLOBALS[@]} )); then printf 'NPM_GLOBALS+=(%q)\n' "${NPM_GLOBALS[@]}"; fi
}

# Runs a script from this repo inside the VM, with the settings prepended. It's
# saved to a file first so that commands in it can't consume the rest of it from
# stdin.
run_in_vm() {
  { vm_config; cat "${REPO_ROOT}/$1"; } | vm_ssh '
    script=$(mktemp) && cat > "$script" && bash "$script" < /dev/null
    status=$?
    rm -f "$script"
    exit $status
  '
}

# ---------------------------------------------------------------------------
# 5. Tooling inside the VM
# ---------------------------------------------------------------------------
echo "Setting up the VM..."
run_in_vm vm/setup.sh
run_in_vm vm/extras.sh
if [[ -f "${REPO_ROOT}/local/extras.sh" ]]; then
  echo "Running local/extras.sh..."
  run_in_vm local/extras.sh
fi

# ---------------------------------------------------------------------------
# 6. Agent instructions
#
# The text goes in its own file, replaced each time. ~/.claude/CLAUDE.md only
# gains a line importing it, so anything else in there is kept.
# local/agent-instructions.md, if present, is added at the end.
# ---------------------------------------------------------------------------
echo "Installing agent instructions..."
{
  cat "${REPO_ROOT}/vm/agent-instructions.md"
  if [[ -f "${REPO_ROOT}/local/agent-instructions.md" ]]; then
    echo
    cat "${REPO_ROOT}/local/agent-instructions.md"
  fi
} | sed -e "s|{{SHARE_DIR}}|${SHARE_DIR}|g" \
    -e "s|{{SHARE_VM_DIR}}|${SHARE_VM_DIR}|g" \
    -e "s|{{FORWARDED_PORTS}}|${FORWARDED_PORTS}|g" \
  | vm_ssh '
      set -e
      mkdir -p ~/.claude
      cat > ~/.claude/claude-box.md
      touch ~/.claude/CLAUDE.md
      grep -qxF "@claude-box.md" ~/.claude/CLAUDE.md \
        || printf "\n@claude-box.md\n" >> ~/.claude/CLAUDE.md
    '

# ---------------------------------------------------------------------------
# 7. Drop folder
# ---------------------------------------------------------------------------
if [[ "$SHARE_ENABLED" == "true" ]]; then
  bash "${REPO_ROOT}/host/share.sh" on
else
  bash "${REPO_ROOT}/host/share.sh" off
fi

# ---------------------------------------------------------------------------
# 8. Git repos
#
# Last, so that a repo that can't be cloned doesn't hold up anything else.
# Expected on a new VM with private repos, as gh isn't authenticated yet.
# ---------------------------------------------------------------------------
echo "Setting up git repos..."
if ! run_in_vm vm/repos.sh; then
  echo "" >&2
  echo "Everything is set up except the git repos (see above)." >&2
  echo "If this is a new VM, follow docs/auth.md to authenticate, then re-run this script." >&2
  exit 1
fi

echo ""
echo "Setup complete. If this is a new VM, follow docs/auth.md to authenticate."
