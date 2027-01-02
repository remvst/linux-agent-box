#!/usr/bin/env bash
# Runs on the Mac host. Makes T3 Code reachable over HTTPS from other devices on
# the local network, at https://<mac name>.local:<LAN_PORT>.
#
#   device --HTTPS--> Caddy on the Mac --SSH--> T3 Code on the VM's localhost
#
# Anyone on the network can load the page while this is on: T3 Code's pairing is
# what keeps them out. It survives sleep and dropped connections, but is off
# again after you log out or reboot. The Mac is kept from sleeping while LAN
# access is on (the screen can still lock).
#
# Usage: bash host/lan.sh on|off|status
#        bash host/lan.sh pair <device-label>
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config.sh
source "${REPO_ROOT}/config.sh"

T3_PORT=3773
DOMAIN="gui/$(id -u)"
TUNNEL_LABEL="local.${VM_NAME}.lan-tunnel"
CADDY_LABEL="local.${VM_NAME}.lan-caddy"
CAFFEINATE_LABEL="local.${VM_NAME}.lan-caffeinate"

# Holds the private key of the certificate authority, so keep it private. The
# plists live here rather than in ~/Library/LaunchAgents so that launchd doesn't
# start the jobs again at the next login.
STATE_DIR="$HOME/.local/state/${VM_NAME}-lan"
SOCKET="${STATE_DIR}/t3.sock"
URL_FILE="${STATE_DIR}/url"
LOG="${STATE_DIR}/lan.log"
ROOT_CERT="${STATE_DIR}/caddy/pki/authorities/local/root.crt"

is_running() { launchctl print "${DOMAIN}/$1" &>/dev/null; }

stop_job() {
  launchctl bootout "${DOMAIN}/$1" 2>/dev/null || true
  # bootout can return before the job is gone, which makes bootstrap fail
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    is_running "$1" || return 0
    sleep 1
  done
  echo "Could not stop $1." >&2
  return 1
}

# start_job <label> <command> [args...]
start_job() {
  local plist="${STATE_DIR}/$1.plist"
  python3 - "$plist" "$LOG" "$@" <<'PY'
import plistlib, sys
path, log, label, *args = sys.argv[1:]
with open(path, "wb") as f:
    plistlib.dump({
        "Label": label, "ProgramArguments": args,
        "RunAtLoad": True, "KeepAlive": True,
        "StandardOutPath": log, "StandardErrorPath": log,
    }, f)
PY
  launchctl bootstrap "$DOMAIN" "$plist"
}

stop_all() {
  local failed=0
  stop_job "$CADDY_LABEL" || failed=1
  stop_job "$TUNNEL_LABEL" || failed=1
  stop_job "$CAFFEINATE_LABEL" || failed=1
  rm -f "$SOCKET" "$URL_FILE"
  return "$failed"
}

# Looks up the VM's address on each start, as its IP can change. Skips the rest
# of ~/.ssh/config so as not to take the ports an interactive session forwards.
# shellcheck disable=SC2016
TUNNEL_SCRIPT='
  ip=$(ssh -G "$1" | awk "\$1 == \"hostname\" { print \$2 }")
  exec ssh -F /dev/null -N -i "$2" -L "$3:127.0.0.1:$4" \
    -o BatchMode=yes -o ExitOnForwardFailure=yes -o StreamLocalBindUnlink=yes \
    -o ConnectTimeout=10 -o ServerAliveInterval=15 -o ServerAliveCountMax=3 \
    "ubuntu@$ip"
'

# Connects locally, but checks the certificate as another device would.
probe() {
  local url="$1" address="${1#https://}"
  curl -fsS -o /dev/null --max-time 5 --cacert "$ROOT_CERT" \
    --resolve "${address}:127.0.0.1" "$url"
}

case "${1:-}" in
  on)
    if ! command -v caddy &>/dev/null; then
      echo "Installing Caddy..."
      brew install caddy
    fi
    caddy="$(command -v caddy)"
    host="${LAN_HOST:-$(scutil --get LocalHostName).local}"
    host="$(printf '%s' "$host" | tr '[:upper:]' '[:lower:]')"
    if [[ ! "$host" =~ ^[a-z0-9][a-z0-9.-]*$ || ! "$LAN_PORT" =~ ^[0-9]+$ ]]; then
      echo "Invalid LAN_HOST or LAN_PORT: '${host}:${LAN_PORT}'." >&2
      exit 1
    fi
    url="https://${host}:${LAN_PORT}"

    umask 077
    mkdir -p "$STATE_DIR"
    chmod 700 "$STATE_DIR"
    stop_all
    : > "$LOG"

    cat > "${STATE_DIR}/Caddyfile" <<CADDY
{
	admin off
	auto_https disable_redirects
	skip_install_trust
	storage file_system "${STATE_DIR}/caddy"
}
${url} {
	tls internal
	reverse_proxy "unix/${SOCKET}"
}
CADDY
    "$caddy" validate --adapter caddyfile --config "${STATE_DIR}/Caddyfile" >/dev/null 2>"$LOG" \
      || { cat "$LOG" >&2; exit 1; }

    # Don't leave it half on if anything below fails
    trap 'stop_all || true' EXIT
    start_job "$TUNNEL_LABEL" /bin/bash -c "$TUNNEL_SCRIPT" tunnel \
      "$VM_NAME" "$SSH_KEY" "$SOCKET" "$T3_PORT"
    start_job "$CADDY_LABEL" "$caddy" run --adapter caddyfile --config "${STATE_DIR}/Caddyfile"
    start_job "$CAFFEINATE_LABEL" /usr/bin/caffeinate -i

    echo "Waiting for ${url}..."
    ready=false
    for _ in $(seq 1 20); do
      if [[ -f "$ROOT_CERT" ]] && probe "$url" 2>/dev/null; then ready=true; break; fi
      sleep 1
    done
    if [[ "$ready" != true ]]; then
      echo "T3 Code did not respond, turning LAN access off. Is the VM running? Log:" >&2
      tail -n 20 "$LOG" >&2
      exit 1
    fi
    printf '%s\n' "$url" > "$URL_FILE"
    trap - EXIT

    echo "On: ${url}"
    echo "Each device must trust this certificate once (see docs/lan.md):"
    echo "  ${ROOT_CERT}"
    openssl x509 -in "$ROOT_CERT" -noout -fingerprint -sha256 | sed 's/^/  /'
    echo "Then pair it:  bash host/lan.sh pair <device-label>"
    echo "Turn it off before joining a network you don't trust:  bash host/lan.sh off"
    ;;
  off)
    stop_all
    echo "Off. The certificate is kept, so devices won't need to trust a new one."
    ;;
  status)
    if ! is_running "$CADDY_LABEL" && ! is_running "$TUNNEL_LABEL"; then
      echo "Off"
    elif [[ -f "$URL_FILE" ]] && probe "$(cat "$URL_FILE")"; then
      echo "On: $(cat "$URL_FILE")"
    else
      echo "On, but T3 Code is not responding. Log (${LOG}):"
      tail -n 10 "$LOG" 2>/dev/null || true
      exit 1
    fi
    ;;
  pair)
    label="${2:-}"
    if [[ ! "$label" =~ ^[A-Za-z0-9_-]+$ ]]; then
      echo "Usage: bash host/lan.sh pair <device-label>  (letters, digits, - and _)" >&2
      exit 1
    fi
    if [[ ! -f "$URL_FILE" ]] || ! is_running "$CADDY_LABEL"; then
      echo "LAN access is off. Turn it on first: bash host/lan.sh on" >&2
      exit 1
    fi
    output="$(ssh -o BatchMode=yes -o ClearAllForwardings=yes "$VM_NAME" \
      "export PATH=\"\$HOME/.local/bin:\$PATH\"; t3 auth pairing create --ttl 5m --label '${label}' --base-url '$(cat "$URL_FILE")'")"
    link="$(printf '%s\n' "$output" | grep -oE 'https://[^ ]+' | head -n 1 || true)"
    if [[ -z "$link" ]]; then
      echo "Failed to get a pairing link." >&2
      exit 1
    fi
    echo "Open this on '${label}' within 5 minutes. It works once, so don't share it:"
    echo "  ${link}"
    if command -v qrencode >/dev/null; then
      printf '%s' "$link" | qrencode -t ANSIUTF8
    else
      echo "(To get a QR code here, run: brew install qrencode)"
    fi
    ;;
  *)
    echo "Usage: bash host/lan.sh on|off|status|pair <device-label>" >&2
    exit 1
    ;;
esac
