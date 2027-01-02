# Your settings. Anything set here replaces the default in ../config.sh. The
# commented-out values are the defaults: uncomment a line to change it. Apply
# changes with: bash host/setup.sh

# VM name, also used as the SSH host: ssh claude-box
# VM_NAME="claude-box"

# VM resources. Changing them on an existing VM restarts it (host/setup.sh asks
# first). The disk can only grow.
# VM_CPUS=4
# VM_MEMORY="8G"
# VM_DISK="30G"

# Swap inside the VM. Only used on first setup; later changes are ignored.
# SWAP_SIZE="8G"

# SSH key on the Mac, created if missing
# SSH_KEY="$HOME/.ssh/id_ed25519"

# VM ports forwarded to the Mac. Keep 3773, which is T3 Code. Only written to
# ~/.ssh/config on first setup: to change them later, edit the LocalForward lines
# there too.
# FORWARDED_PORTS="3773 5173 4173 8080"

# One-way drop folder, copied from the Mac into the VM
# SHARE_ENABLED=true
# SHARE_DIR="$HOME/agent-share"   # on the Mac
# SHARE_VM_DIR="share"            # in the VM, relative to ~ (overwritten by syncs)

# T3 Code over HTTPS for other devices on your network (see docs/lan.md). Apply
# changes with: bash host/lan.sh on
# LAN_PORT=8443
# LAN_HOST=""   # empty: the Mac's Bonjour name, <name>.local

# Git repos to clone into ~/projects in the VM and add to T3 Code
GIT_REPOS=(
  # owner/repo
  # https://gitlab.com/owner/repo.git
)

# Extra apt packages
APT_PACKAGES=(
  # ffmpeg        # audio/video processing
  # jq            # JSON CLI
  # ripgrep       # fast grep
  # fd-find       # fast find (binary: fdfind)
  # sqlite3
  # postgresql-client
  # redis-tools
  # python3-pip
)

# Extra global npm packages
NPM_GLOBALS=(
  # typescript
  # tsx
  # prettier
)
