#!/usr/bin/env bash
# Runs inside the VM. Clones each repo in GIT_REPOS (config.sh) into ~/projects
# and adds it to T3 Code. Safe to re-run: existing clones are never modified.
#   cat config.sh vm/repos.sh | ssh claude-box bash
set -euo pipefail

PROJECTS_DIR="$HOME/projects"
export PATH="$HOME/.local/bin:$PATH"

# Fail instead of waiting for a password or passphrase.
export GIT_TERMINAL_PROMPT=0
export GIT_SSH_COMMAND="${GIT_SSH_COMMAND:-ssh -o BatchMode=yes}"

if ! declare -p GIT_REPOS &>/dev/null; then
  echo "GIT_REPOS is not set. Run: cat config.sh vm/repos.sh | ssh claude-box bash" >&2
  exit 1
fi

if [[ ${#GIT_REPOS[@]} -eq 0 ]]; then
  echo "No repos listed in GIT_REPOS (config.sh); nothing to do."
  exit 0
fi

# Reduces any clone URL to lowercase "owner/repo", so HTTPS and SSH URLs match.
repo_id() {
  local url="${1%/}"
  url="${url%.git}"
  url="${url//://}"
  echo "${url,,}" | awk -F/ '{print $(NF-1) "/" $NF}'
}

mkdir -p "$PROJECTS_DIR"
failed=()

# This script is itself read from stdin, so child commands get </dev/null to
# stop them from consuming the rest of it.
for repo in "${GIT_REPOS[@]}"; do
  if [[ "$repo" =~ ^[A-Za-z0-9_-]+/[A-Za-z0-9._-]+$ ]]; then
    url="https://github.com/${repo%.git}.git"
  else
    url="$repo"
  fi
  name="$(basename "${url%/}" .git)"
  dest="${PROJECTS_DIR}/${name}"

  if [[ -e "$dest" ]]; then
    origin="$(git -C "$dest" config --get remote.origin.url </dev/null || true)"
    if [[ -z "$origin" || "$(repo_id "$origin")" != "$(repo_id "$url")" ]]; then
      echo "Cannot clone ${repo}: ${dest} exists and is not a clone of it." >&2
      failed+=("$repo")
      continue
    fi
    echo "${repo}: already cloned at ${dest}."
  else
    echo "Cloning ${repo} into ${dest}..."
    if ! git clone "$url" "$dest" </dev/null; then
      failed+=("$repo")
      continue
    fi
  fi

  # Add to T3 Code; being there already is fine.
  if command -v t3 &>/dev/null; then
    if ! output="$(t3 project add "$dest" </dev/null 2>&1)" \
        && [[ "$output" != *ProjectAlreadyExistsError* ]]; then
      echo "Warning: could not add ${dest} to T3 Code: ${output}" >&2
    fi
  fi
done

if [[ ${#failed[@]} -gt 0 ]]; then
  echo "" >&2
  echo "Failed: ${failed[*]}" >&2
  echo "Check the names above, and that gh is authenticated with access (docs/auth.md)." >&2
  exit 1
fi

echo "Repos done."
