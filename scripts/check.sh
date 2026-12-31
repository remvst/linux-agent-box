#!/usr/bin/env bash
# Health check: verifies SSH, forwarded ports, and GitHub branch-protection
# rules for the repos the bot account has access to.
#
# Usage (run on the Mac host):
#   bash scripts/check.sh
#   PORTS="3773 5173" bash scripts/check.sh   # check only specific ports
#   REPOS="owner/repo1 owner/repo2" bash scripts/check.sh
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../config.sh
source "${REPO_ROOT}/config.sh"

PORTS="${PORTS:-$FORWARDED_PORTS}"
REPOS="${REPOS:-}"  # space-separated owner/repo pairs; auto-detected if empty

PASS=0
FAIL=0

ok()   { echo "  [OK]  $*"; ((PASS++)); }
fail() { echo "  [FAIL] $*"; ((FAIL++)); }
section() { echo ""; echo "==> $*"; }

# ---------------------------------------------------------------------------
# 1. VM running
# ---------------------------------------------------------------------------
section "VM status"
status=$(multipass list --format csv 2>/dev/null | awk -F',' -v n="${VM_NAME}" '$1==n{print $2}')
if [[ "$status" == "Running" ]]; then
  ok "VM '${VM_NAME}' is Running"
else
  fail "VM '${VM_NAME}' status: '${status:-not found}'"
fi

# ---------------------------------------------------------------------------
# 2. SSH connectivity
# ---------------------------------------------------------------------------
section "SSH"
if ssh -o BatchMode=yes -o ConnectTimeout=5 "${VM_NAME}" "echo ok" &>/dev/null; then
  ok "SSH to '${VM_NAME}'"
else
  fail "SSH to '${VM_NAME}' failed"
fi

# ---------------------------------------------------------------------------
# 3. Forwarded ports (probe from host — the SSH tunnel must be active)
# ---------------------------------------------------------------------------
section "Forwarded ports (requires active SSH tunnel)"
for port in $PORTS; do
  if nc -z -w3 127.0.0.1 "$port" 2>/dev/null; then
    ok "Port $port is reachable on localhost"
  else
    fail "Port $port not reachable on localhost (is 'ssh ${VM_NAME}' running?)"
  fi
done

# ---------------------------------------------------------------------------
# 4. Tooling inside the VM
# ---------------------------------------------------------------------------
section "VM tooling"
declare -A TOOL_CMDS=(
  [node]="node --version"
  [pnpm]="pnpm --version"
  [gh]="gh --version"
  [claude]="claude --version"
  [t3]="t3 --version"
)
for tool in "${!TOOL_CMDS[@]}"; do
  cmd="${TOOL_CMDS[$tool]}"
  if ssh -o BatchMode=yes -o ConnectTimeout=5 "${VM_NAME}" \
      "export PATH=\"\$HOME/.local/bin:\$PATH\"; ${cmd}" &>/dev/null; then
    version=$(ssh -o BatchMode=yes "${VM_NAME}" \
      "export PATH=\"\$HOME/.local/bin:\$PATH\"; ${cmd} 2>/dev/null | head -1")
    ok "${tool}: ${version}"
  else
    fail "${tool} not found inside VM"
  fi
done

# ---------------------------------------------------------------------------
# 5. gh auth inside the VM
# ---------------------------------------------------------------------------
section "GitHub auth (VM)"
if ssh -o BatchMode=yes "${VM_NAME}" "gh auth status" &>/dev/null; then
  ok "gh is authenticated"
else
  fail "gh is NOT authenticated — run 'gh auth login --with-token' inside the VM"
fi

# ---------------------------------------------------------------------------
# 6. Branch protection
# ---------------------------------------------------------------------------
section "Branch protection"

# Auto-detect repos from gh if none were specified
if [[ -z "$REPOS" ]]; then
  REPOS=$(ssh -o BatchMode=yes "${VM_NAME}" \
    "gh repo list --limit 50 --json nameWithOwner -q '.[].nameWithOwner'" 2>/dev/null || true)
fi

if [[ -z "$REPOS" ]]; then
  echo "  (no repos to check; set REPOS='owner/repo ...' or authenticate gh in the VM)"
else
  for repo in $REPOS; do
    # gh api returns non-zero when branch protection is not configured
    result=$(ssh -o BatchMode=yes "${VM_NAME}" \
      "gh api repos/${repo}/branches/main/protection 2>&1" || true)

    if echo "$result" | grep -q '"url"'; then
      # Pull out key rules
      enforce_admins=$(echo "$result" \
        | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('enforce_admins',{}).get('enabled','false'))" 2>/dev/null || echo "false")
      required_reviews=$(echo "$result" \
        | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('required_pull_request_reviews',{}).get('required_approving_review_count',0))" 2>/dev/null || echo "0")
      dismiss_stale=$(echo "$result" \
        | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('required_pull_request_reviews',{}).get('dismiss_stale_reviews','false'))" 2>/dev/null || echo "false")
      allow_force_pushes=$(echo "$result" \
        | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('allow_force_pushes',{}).get('enabled','false'))" 2>/dev/null || echo "false")

      summary="${repo}/main: protection enabled | approvals=${required_reviews} dismiss_stale=${dismiss_stale} enforce_admins=${enforce_admins} allow_force_pushes=${allow_force_pushes}"

      # Treat protection as passing only when all three critical rules hold:
      #   1. PRs are required (no direct pushes)
      #   2. Admins are not exempt (enforce_admins=true)
      #   3. Force pushes are blocked
      branch_ok=true
      [[ "$required_reviews" == "0" ]] && { fail "${repo}/main: required PR reviews = 0 (direct push to main is allowed)"; branch_ok=false; }
      [[ "$enforce_admins" != "True" && "$enforce_admins" != "true" ]] && { fail "${repo}/main: enforce_admins=false (admins can push directly to main)"; branch_ok=false; }
      [[ "$allow_force_pushes" == "True" || "$allow_force_pushes" == "true" ]] && { fail "${repo}/main: force pushes are allowed"; branch_ok=false; }
      [[ "$branch_ok" == "true" ]] && ok "$summary"
    elif echo "$result" | grep -q "Branch not protected"; then
      fail "${repo}/main: branch protection is NOT enabled"
    else
      fail "${repo}/main: could not check protection (permissions or branch missing)"
    fi
  done
fi

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
echo ""
echo "================================"
echo "  Passed: ${PASS}  Failed: ${FAIL}"
echo "================================"
[[ $FAIL -eq 0 ]]
