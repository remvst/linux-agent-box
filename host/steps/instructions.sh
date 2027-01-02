#!/usr/bin/env bash
# Installs the agent instructions in the VM. Run by host/setup.sh.
#
# The text goes in its own file, replaced each time. ~/.claude/CLAUDE.md only
# gains a line importing it, so anything else in there is kept.
# local/agent-instructions.md, if present, is added at the end.
set -euo pipefail

# shellcheck source=../lib.sh
source "$(dirname "$0")/../lib.sh"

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
