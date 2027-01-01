# Your settings. Anything set here replaces the default in ../config.sh, which
# lists all available settings. Apply changes with: bash host/setup.sh

# VM_MEMORY="16G"
# SHARE_DIR="$HOME/agent-share"

# Git identity for commits made in the VM
# GIT_USER_NAME="my-bot"
# GIT_USER_EMAIL="my-bot@users.noreply.github.com"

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
