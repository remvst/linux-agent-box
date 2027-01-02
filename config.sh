#!/usr/bin/env bash
# Default configuration. Don't edit this file: put your changes in
# local/config.sh, which is ignored by git (see local.example/), then re-run
# host/setup.sh.
#
# Non-list settings can also be set for one run: VM_NAME=my-box bash host/setup.sh
# Priority: inline, then local/config.sh, then the defaults below.
# Must stay compatible with macOS's bash 3.2.

# Remember inline values, to restore them at the end.
_config_vars="VM_NAME VM_CPUS VM_MEMORY VM_DISK SWAP_SIZE SSH_KEY FORWARDED_PORTS
  SHARE_ENABLED SHARE_DIR SHARE_VM_DIR LAN_PORT LAN_HOST"
for _var in $_config_vars; do
  unset "_inline_${_var}"
  if [[ -n "${!_var:-}" ]]; then
    printf -v "_inline_${_var}" '%s' "${!_var}"
  fi
done

# VM identity
export VM_NAME="claude-box"

# Multipass resources. If you change them later, host/setup.sh offers to resize
# the VM, which restarts it. The disk can only grow.
export VM_CPUS=4
export VM_MEMORY="8G"
export VM_DISK="30G"

# Swap (created inside the VM on first setup; later changes are ignored)
export SWAP_SIZE="8G"

# SSH key on the host
export SSH_KEY="$HOME/.ssh/id_ed25519"

# Ports forwarded from host localhost → VM localhost while an SSH session is open.
# T3 Code (3773) needs this, as it only listens on the VM's localhost. Dev servers
# don't: open them at the VM's IP. Applied to ~/.ssh/config by host/setup.sh and
# scripts/start.sh.
export FORWARDED_PORTS="3773"

# One-way drop folder (host → VM), applied by host/setup.sh
export SHARE_ENABLED=true
export SHARE_DIR="$HOME/agent-share"   # on the host; the VM never gets access to it
export SHARE_VM_DIR="share"            # in the VM, relative to ~ (overwritten by syncs)

# T3 Code over HTTPS for other devices on the local network (host/lan.sh on|off)
export LAN_PORT=8443
export LAN_HOST=""   # empty: the Mac's Bonjour name, <name>.local

# Git repos to clone into ~/projects inside the VM and add to T3 Code.
# "owner/repo" for GitHub, or a full git URL. Existing clones are left untouched.
GIT_REPOS=()

# Extra packages to install in the VM
APT_PACKAGES=()
NPM_GLOBALS=()

# ---------------------------------------------------------------------------
# Your overrides
# ---------------------------------------------------------------------------
_local_config="$(dirname "${BASH_SOURCE[0]}")/local/config.sh"
if [[ -f "$_local_config" ]]; then
  # shellcheck source=/dev/null
  source "$_local_config"
fi

for _var in $_config_vars; do
  _inline="_inline_${_var}"
  if [[ -n "${!_inline:-}" ]]; then
    export "${_var}=${!_inline}"
  fi
  unset "$_inline"
done
unset _config_vars _var _inline _local_config
