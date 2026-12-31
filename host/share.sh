#!/usr/bin/env bash
# Runs on the Mac host. Manages the one-way drop folder: anything placed in
# SHARE_DIR is copied into the VM within seconds. The VM gets a copy only, with
# no read or write access to the host folder.
#
# Usage: bash host/share.sh on|off|status
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config.sh
source "${REPO_ROOT}/config.sh"

LABEL="local.${VM_NAME}.share"
PLIST="$HOME/Library/LaunchAgents/${LABEL}.plist"
LOG="$HOME/Library/Logs/${LABEL}.log"
# Installed outside the repo: launchd can't read scripts in ~/Documents etc.
INSTALL_DIR="$HOME/Library/Application Support/${LABEL}"
SYNC="${INSTALL_DIR}/share-sync.sh"
DOMAIN="gui/$(id -u)"

stop_agent() {
  launchctl bootout "${DOMAIN}/${LABEL}" 2>/dev/null || true
  # bootout can return before the job is gone, which makes bootstrap fail
  for _ in 1 2 3 4 5; do
    launchctl print "${DOMAIN}/${LABEL}" &>/dev/null || return 0
    sleep 1
  done
}

case "${1:-}" in
  on)
    # Syncing deletes extra files in the VM folder, so insist on a plain
    # subfolder name rather than ~ or a path elsewhere.
    if [[ ! "$SHARE_VM_DIR" =~ ^[A-Za-z0-9_][A-Za-z0-9_-]*$ ]]; then
      echo "SHARE_VM_DIR must be a simple folder name, got '${SHARE_VM_DIR}'." >&2
      exit 1
    fi
    mkdir -p "$SHARE_DIR"
    src="$(cd "$SHARE_DIR" && pwd -P)"
    home="$(cd "$HOME" && pwd -P)"
    case "${home}/" in
      "${src%/}/"*) echo "Refusing to share '${src}': it contains your home folder." >&2; exit 1 ;;
    esac
    case "$src" in
      "$home"/.*|"$home/Library"|"$home/Library/"*|"$home/Documents"|"$home/Desktop"|"$home/Downloads")
        echo "Refusing to share '${src}': use a dedicated folder." >&2; exit 1 ;;
    esac

    stop_agent
    mkdir -p "$INSTALL_DIR" "$(dirname "$PLIST")" "$(dirname "$LOG")"
    cp "${REPO_ROOT}/host/share-sync.sh" "$SYNC"

    echo "Testing sync to '${VM_NAME}'..."
    /bin/bash "$SYNC" --once "$src" "$VM_NAME" "$SHARE_VM_DIR"

    python3 - "$PLIST" "$LABEL" "$LOG" /bin/bash "$SYNC" "$src" "$VM_NAME" "$SHARE_VM_DIR" <<'PY'
import plistlib, sys
path, label, log, *args = sys.argv[1:]
with open(path, "wb") as f:
    plistlib.dump({
        "Label": label, "ProgramArguments": args,
        "RunAtLoad": True, "KeepAlive": True,
        "StandardOutPath": log, "StandardErrorPath": log,
    }, f)
PY
    launchctl bootstrap "$DOMAIN" "$PLIST"
    echo "On. Drop files in ${src}; they appear in the VM at ~/${SHARE_VM_DIR}."
    ;;
  off)
    stop_agent
    rm -f "$PLIST" "$SYNC"
    rmdir "$INSTALL_DIR" 2>/dev/null || true
    echo "Off. Files already copied remain in the VM at ~/${SHARE_VM_DIR}."
    ;;
  status)
    if launchctl print "${DOMAIN}/${LABEL}" &>/dev/null; then
      echo "On: ${SHARE_DIR} -> ${VM_NAME}:~/${SHARE_VM_DIR}"
    else
      echo "Off"
    fi
    if [[ -f "$LOG" ]]; then tail -n 5 "$LOG"; fi
    ;;
  *)
    echo "Usage: bash host/share.sh on|off|status" >&2
    exit 1
    ;;
esac
