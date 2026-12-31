#!/usr/bin/env bash
# Runs on the Mac host. Installs vm/agent-instructions.md in the VM so Claude
# Code loads it in every session. Safe to re-run, e.g. after editing that file
# or config.sh.
#
# The text goes in its own file, ~/.claude/claude-box.md, which is replaced each
# time. ~/.claude/CLAUDE.md only gains a line importing it, so anything else in
# there is kept.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config.sh
source "${REPO_ROOT}/config.sh"

sed -e "s|{{SHARE_DIR}}|${SHARE_DIR}|g" \
    -e "s|{{SHARE_VM_DIR}}|${SHARE_VM_DIR}|g" \
    -e "s|{{FORWARDED_PORTS}}|${FORWARDED_PORTS}|g" \
    "${REPO_ROOT}/vm/agent-instructions.md" \
  | ssh -o BatchMode=yes -o ClearAllForwardings=yes "${VM_NAME}" '
      set -e
      mkdir -p ~/.claude
      cat > ~/.claude/claude-box.md
      touch ~/.claude/CLAUDE.md
      grep -qxF "@claude-box.md" ~/.claude/CLAUDE.md \
        || printf "\n@claude-box.md\n" >> ~/.claude/CLAUDE.md
    '

echo "Installed. New Claude Code sessions in '${VM_NAME}' will load the instructions."
