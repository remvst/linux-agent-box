#!/usr/bin/env bash
# Runs inside the claude-box VM. Installs all required tooling. Safe to re-run.
set -euo pipefail

# ---------------------------------------------------------------------------
# 0. Swap (prevents OOM kills during heavy builds / LLM tool use)
# ---------------------------------------------------------------------------
SWAP_FILE="${SWAP_FILE:-/swapfile}"
SWAP_SIZE="${SWAP_SIZE:-8G}"
if [[ ! -f "$SWAP_FILE" ]]; then
  echo "Creating ${SWAP_SIZE} swapfile at ${SWAP_FILE}..."
  sudo fallocate -l "$SWAP_SIZE" "$SWAP_FILE"
  sudo chmod 600 "$SWAP_FILE"
  sudo mkswap "$SWAP_FILE"
  sudo swapon "$SWAP_FILE"
  grep -qxF "${SWAP_FILE} none swap sw 0 0" /etc/fstab \
    || echo "${SWAP_FILE} none swap sw 0 0" | sudo tee -a /etc/fstab
else
  echo "Swapfile already exists at ${SWAP_FILE}."
fi

# ---------------------------------------------------------------------------
# 1. System packages
# ---------------------------------------------------------------------------
echo "Installing system packages..."
sudo apt-get update -qq
sudo apt-get install -y curl git ca-certificates gnupg

# Git identity; left alone when not configured
if [[ -n "${GIT_USER_NAME:-}" ]]; then
  git config --global user.name "$GIT_USER_NAME"
fi
if [[ -n "${GIT_USER_EMAIL:-}" ]]; then
  git config --global user.email "$GIT_USER_EMAIL"
fi

# ---------------------------------------------------------------------------
# 2. Node.js 22 LTS
# ---------------------------------------------------------------------------
if ! node --version 2>/dev/null | grep -q "^v22"; then
  echo "Installing Node.js 22..."
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
  sudo apt-get install -y nodejs
else
  echo "Node.js 22 already installed: $(node --version)"
fi

# ---------------------------------------------------------------------------
# 3. pnpm
# ---------------------------------------------------------------------------
if ! command -v pnpm &>/dev/null; then
  echo "Enabling pnpm via Corepack..."
  sudo corepack enable
  sudo corepack prepare pnpm@latest --activate
else
  echo "pnpm already installed: $(pnpm --version)"
fi

# ---------------------------------------------------------------------------
# 4. GitHub CLI
# ---------------------------------------------------------------------------
if ! command -v gh &>/dev/null; then
  echo "Installing GitHub CLI..."
  sudo mkdir -p -m 755 /etc/apt/keyrings
  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg \
    | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null
  sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" \
    | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null
  sudo apt-get update -qq && sudo apt-get install -y gh
else
  echo "gh already installed: $(gh --version | head -1)"
fi

# ---------------------------------------------------------------------------
# 5. Claude Code
# ---------------------------------------------------------------------------
if ! command -v claude &>/dev/null; then
  echo "Installing Claude Code..."
  sudo npm install -g @anthropic-ai/claude-code
else
  echo "Claude Code already installed: $(claude --version 2>/dev/null || echo 'unknown')"
fi

# ---------------------------------------------------------------------------
# 6. T3 Code
# ---------------------------------------------------------------------------
if ! command -v t3 &>/dev/null && [[ ! -f "$HOME/.local/bin/t3" ]]; then
  echo "Installing T3 Code..."
  curl -fsSL https://t3.codes/install.sh | sh
else
  echo "T3 Code already installed."
fi

# Ensure ~/.local/bin is on PATH
if ! grep -q '\.local/bin' ~/.bashrc; then
  echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.bashrc
fi
export PATH="$HOME/.local/bin:$PATH"

# Default new threads to their own git worktree, so parallel agents don't share
# a checkout. Written before the service starts; an existing choice is kept.
T3_SETTINGS="${T3CODE_HOME:-$HOME/.t3}/userdata/settings.json"
node - "$T3_SETTINGS" <<'EOF' || echo "Warning: could not update ${T3_SETTINGS}; set the default in T3 Code's settings." >&2
const fs = require("fs");
const path = require("path");
const file = process.argv[2];
const exists = fs.existsSync(file);
const settings = exists ? JSON.parse(fs.readFileSync(file, "utf8")) : {};
if (settings.defaultThreadEnvMode !== undefined) {
  console.log(`T3 Code thread default already set: ${settings.defaultThreadEnvMode}`);
} else {
  settings.defaultThreadEnvMode = "worktree";
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, JSON.stringify(settings, null, 2) + "\n", { mode: 0o600 });
  console.log("T3 Code: new threads now default to a new worktree.");
  if (exists) console.log("If T3 Code is already running, apply it with: t3 service restart");
}
EOF

# Install T3 as a system service. Skipped if present: reinstalling could restart
# it and interrupt running agents.
if [[ -f ~/.config/systemd/user/t3code.service ]]; then
  echo "T3 Code service already installed."
elif command -v t3 &>/dev/null; then
  t3 service install 2>/dev/null || true
fi

# ---------------------------------------------------------------------------
# 7. Projects directory
# ---------------------------------------------------------------------------
mkdir -p ~/projects

echo ""
echo "VM setup complete."
