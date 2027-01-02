# shellcheck shell=bash
# Shared by host/setup.sh, host/steps/ and some of scripts/. Sourced, not run:
# loads the config and defines helpers for talking to the VM.
# Must stay compatible with macOS's bash 3.2.

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../config.sh
source "${REPO_ROOT}/config.sh"

# Waits up to a minute for the VM to accept commands. Fails if it doesn't.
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

# Runs a command in the VM over SSH. ClearAllForwardings avoids clashing
# with the ports held by an open interactive session.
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

# Points the VM's existing block in ~/.ssh/config at its current IP and
# FORWARDED_PORTS, and refreshes its known_hosts entry. Forwards from a port to
# the same port in the VM are replaced; anything else in the block is kept.
sync_ssh_config() {
  local ssh_config="$HOME/.ssh/config" ip port settings updated
  ip=$(multipass info "${VM_NAME}" --format json \
    | python3 -c "import sys,json; print(json.load(sys.stdin)['info']['${VM_NAME}']['ipv4'][0])")
  echo "VM IP: ${ip}"

  settings="  HostName ${ip}"
  for port in $FORWARDED_PORTS; do
    settings+=$'\n'"  LocalForward ${port} 127.0.0.1:${port}"
  done

  # Passed through the environment because macOS's awk rejects newlines in -v
  updated=$(HOST="$VM_NAME" SETTINGS="$settings" awk '
    /^[ \t]*(Host|Match)[ \t]/ { in_block = 0 }
    $0 == "Host " ENVIRON["HOST"] { in_block = 1; print; print ENVIRON["SETTINGS"]; next }
    in_block && $1 == "HostName" { next }
    in_block && $1 == "LocalForward" {
      port = $2; sub(/^.*:/, "", port)
      if ($3 == "127.0.0.1:" port) next
    }
    { print }
  ' "$ssh_config")
  printf '%s\n' "$updated" > "$ssh_config"
  echo "Updated '${VM_NAME}' in ${ssh_config} (forwarded ports: ${FORWARDED_PORTS:-none})."

  ssh-keygen -R "$ip" 2>/dev/null || true
  ssh-keyscan -H "$ip" >> ~/.ssh/known_hosts
}
