#!/usr/bin/env bash
# Generates a T3 Code pairing URL and opens it in the host browser.
# Run once after initial setup, or when re-pairing after a token expiry.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config.sh
source "${REPO_ROOT}/config.sh"

LABEL="${LABEL:-laptop}"

echo "Generating T3 Code pairing URL (label: ${LABEL})..."
url=$(ssh -o BatchMode=yes "${VM_NAME}" \
  "export PATH=\"\$HOME/.local/bin:\$PATH\"; t3 pair --label '${LABEL}'" \
  | grep -o 'https://[^ ]*')

if [[ -z "$url" ]]; then
  echo "Failed to get pairing URL. Is T3 Code running? Try: ssh ${VM_NAME} 't3 serve'"
  exit 1
fi

echo "Opening: ${url}"
open "$url"
