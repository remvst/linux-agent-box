#!/usr/bin/env bash
# Offers to resize an existing VM whose resources differ from the config. Run by
# host/setup.sh.
#
# Multipass only changes a stopped VM, so this asks before restarting it. Disks
# can't shrink. Skipped when there's no terminal to ask in.
set -euo pipefail

# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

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
