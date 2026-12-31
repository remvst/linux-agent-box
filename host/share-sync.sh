#!/bin/bash
# Pushes a host folder into the VM whenever it changes. One-way: the host opens
# every connection and nothing is ever copied back.
#
# Installed and started by host/share.sh; not meant to be run directly.
# Must stay compatible with macOS's bash 3.2.
#
# Usage: share-sync.sh [--once] <host-dir> <ssh-host> <vm-dir>
set -uo pipefail

once=false
if [[ "${1:-}" == "--once" ]]; then once=true; shift; fi
SRC="$1"; HOST="$2"; DEST="$3"

# ClearAllForwardings: don't grab the LocalForward ports from interactive
# sessions. ForwardAgent=no: never expose the host's SSH agent to the VM.
SSH="ssh -o BatchMode=yes -o ConnectTimeout=5 -o ServerAliveInterval=5"
SSH="$SSH -o ClearAllForwardings=yes -o ForwardAgent=no"

# -rt without -l: symlinks are skipped, so a link can't pull in outside files.
sync_once() {
  rsync -rt --delete --exclude .DS_Store -e "$SSH" "$SRC/" "$HOST:$DEST/" 2>&1
}

# Name, size, mtime and ctime of everything in the folder (BSD stat).
fingerprint() {
  find "$SRC" ! -name .DS_Store -exec stat -f '%N|%z|%Fm|%Fc' {} + 2>/dev/null
}

if $once; then sync_once; exit; fi

log() { echo "$(date '+%F %T') $*"; }

synced=""
last_error=""
while true; do
  # Taken before syncing, so changes made during a sync trigger another one.
  current="$(fingerprint)"
  if [[ -z "$current" || "$current" != "$synced" ]]; then
    if output="$(sync_once)"; then
      synced="$current"
      last_error=""
      log "synced"
    else
      # Usually the VM is stopped. Keep retrying, but log each error only once.
      [[ "$output" != "$last_error" ]] && log "sync failed, retrying: $output"
      last_error="$output"
      sleep 8
    fi
  fi
  sleep 2
done
