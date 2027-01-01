#!/usr/bin/env bash
# Box configuration — edit this file, then re-run the setup scripts.
# All variables can also be overridden inline: VM_NAME=my-box bash host/setup.sh

# VM identity
export VM_NAME="claude-box"

# Multipass resources (used only when creating the VM)
export VM_CPUS=4
export VM_MEMORY="8G"
export VM_DISK="30G"

# Swap (created inside the VM)
export SWAP_SIZE="8G"

# SSH key on the host
export SSH_KEY="$HOME/.ssh/id_ed25519"

# Ports forwarded from host localhost → VM localhost
# Used by host/setup.sh (writes ~/.ssh/config) and scripts/check.sh (health check)
export FORWARDED_PORTS="3773 5173 4173 8080"

# One-way drop folder (host → VM), applied by host/setup.sh
export SHARE_ENABLED=true
export SHARE_DIR="$HOME/agent-share"   # on the host; the VM never gets access to it
export SHARE_VM_DIR="share"            # in the VM, relative to ~ (overwritten by syncs)

# T3 Code over HTTPS for other devices on the local network (host/lan.sh on|off)
export LAN_PORT="${LAN_PORT:-8443}"
export LAN_HOST="${LAN_HOST:-}"   # empty: the Mac's Bonjour name, <name>.local

# Git repos to clone into ~/projects inside the VM and add to T3 Code.
# One per line: "owner/repo" for GitHub, or a full git URL. To add repos later,
# edit this list and re-run host/setup.sh; existing clones are left untouched.
# If you push this file to a public repo, the names listed here become public.
GIT_REPOS=(
  # owner/repo
  # https://gitlab.com/owner/repo.git
)
