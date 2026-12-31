# Claude Box: Isolated Multipass VM Setup Guide

A concise reference for setting up, accessing, and troubleshooting an isolated local Ubuntu VM (`claude-box`) running **T3 Code** and **Claude Code** with zero host disk mounts and repo-scoped GitHub access.

---

## 1. Set Up the Box

### A. Restricted GitHub Bot Account & Token
1. Create a separate GitHub account (machine user) with a dedicated email/alias and enable 2FA.
2. From your **main** GitHub account, invite the bot account to only the repos it needs: **Repo → Settings → Collaborators → Add people**. Accept the invites while signed into the bot account.
3. On the **bot account**, create a **Classic Personal Access Token** (`Settings → Developer settings → Personal access tokens → Tokens (classic)`):
   - Expiration: 30–90 days
   - Scopes: **`repo`** and **`read:org`** *(under `admin:org`)*
   - Copy the `ghp_...` token immediately.

### B. Launch the VM (No Host Mounts)
From your **host terminal**:
```bash
# Install Multipass if needed (macOS)
brew install --cask multipass

# Launch isolated VM (use --memory 4G if host RAM <= 16 GB)
multipass launch --name claude-box --cpus 4 --memory 8G --disk 30G
```
*(Never run `multipass mount`.)*

### C. Inject Host SSH Key & Configure `~/.ssh/config`
```bash
# Ensure host SSH key exists
[ -f ~/.ssh/id_ed25519 ] || ssh-keygen -t ed25519 -f ~/.ssh/id_ed25519 -N ""
PUB_KEY="$(cat ~/.ssh/id_ed25519.pub)"

# Copy public key into claude-box (use bash -lc so ~ expands inside the VM)
multipass exec claude-box -- bash -lc "
  mkdir -p ~/.ssh && chmod 700 ~/.ssh && touch ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys
  grep -qxF '$PUB_KEY' ~/.ssh/authorized_keys || printf '%s\n' '$PUB_KEY' >> ~/.ssh/authorized_keys
"

# Grab the VM IPv4 address reliably via JSON
VM_IP=$(multipass info claude-box --format json | python3 -c "import sys, json; print(json.load(sys.stdin)['info']['claude-box']['ipv4'][0])")

# Trust the VM host key
ssh-keygen -R "$VM_IP" 2>/dev/null || true
ssh-keyscan -H "$VM_IP" >> ~/.ssh/known_hosts
```

Add this block to `~/.ssh/config` (and run `chmod 600 ~/.ssh/config`):
```sshconfig
Host claude-box
  HostName <VM_IP>
  User ubuntu
  IdentityFile ~/.ssh/id_ed25519
  LocalForward 3773 127.0.0.1:3773
  LocalForward 5173 127.0.0.1:5173
  LocalForward 4173 127.0.0.1:4173
  LocalForward 8080 127.0.0.1:8080
```

Verify batch SSH access:
```bash
ssh -o BatchMode=yes claude-box "echo ok"
```

### D. Install Tooling Inside `claude-box`
```bash
ssh claude-box 'bash -lc "
  set -e
  mkdir -p ~/projects
  sudo apt-get update && sudo apt-get install -y curl git ca-certificates gnupg

  # Node.js 22 LTS
  curl -fsSL https://deb.nodesource.com/setup_22.x | sudo -E bash -
  sudo apt-get install -y nodejs

  # pnpm (requires sudo for /usr/bin symlink via Corepack)
  sudo corepack enable && sudo corepack prepare pnpm@latest --activate

  # GitHub CLI (gh)
  sudo mkdir -p -m 755 /etc/apt/keyrings
  curl -fsSL https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo tee /etc/apt/keyrings/githubcli-archive-keyring.gpg > /dev/null
  sudo chmod go+r /etc/apt/keyrings/githubcli-archive-keyring.gpg
  echo \"deb [arch=\$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main\" | sudo tee /etc/apt/sources.list.d/github-cli.list > /dev/null
  sudo apt-get update && sudo apt-get install -y gh

  # Claude Code & T3 Code
  sudo npm install -g @anthropic-ai/claude-code
  curl -fsSL https://t3.codes/install.sh | sh
  echo '\''export PATH=\"\$HOME/.local/bin:\$PATH\"'\'' >> ~/.bashrc
  ~/.local/bin/t3 service install 2>/dev/null || true
"'
```

### E. Authenticate Inside `claude-box`
SSH in (`ssh claude-box`), then run:
```bash
# 1. GitHub CLI & Git HTTPS (paste your ghp_ token, Enter, Ctrl+D)
gh auth login --with-token
gh auth setup-git
gh auth status

# 2. Global Git identity for the bot account
git config --global user.name "<bot-username>"
git config --global user.email "<bot-email-or-noreply>"

# 3. Claude Code
claude auth login
claude -p "Reply with OK"
```

---

## 2. Access the Box & Run Projects

### Daily Access
- **SSH + Port Forwarding:** `ssh claude-box`
  - Keeps ports `3773` (T3 Code), `5173` (Vite dev), `4173` (Vite preview), and `8080` forwarded to your Mac.
- **VS Code / Cursor Remote-SSH:** Connect to host `claude-box` and open `/home/ubuntu/projects/<repo-name>`.

### T3 Code Web UI
1. Inside `claude-box`, verify port `3773` is listening (`ss -ltn | grep 3773`; if not, run `t3 serve`).
2. Generate a pairing URL:
   ```bash
   t3 pair --label laptop
   ```
3. Open the URL in your host browser.
4. Clone your repo into `~/projects` (`cd ~/projects && gh repo clone <main-user>/<repo>`) and add `/home/ubuntu/projects/<repo>` as a local project in the T3 Code UI.

### Testing Branches/Worktrees in Your Host Browser
Configure `vite.config.ts` so Vite binds to IPv4/all interfaces on your forwarded port:
```ts
export default defineConfig({
  server: {
    host: '0.0.0.0', // or '127.0.0.1'
    port: 8080,
  },
})
```
Run `pnpm dev` inside the target branch/worktree, then open:
- `http://127.0.0.1:8080/` (or `http://[::1]:8080/`)

---

## 3. Troubleshooting

| Issue | Fix |
| :--- | :--- |
| `Host key verification failed.` | Run `ssh-keygen -R "$VM_IP" && ssh-keyscan -H "$VM_IP" >> ~/.ssh/known_hosts`. |
| `Could not resolve hostname zone1` | Multipass CSV column order shifted. Grab the IP with `multipass info claude-box --format json` (see Section 1C) and update `HostName` in `~/.ssh/config`. |
| `grep: /Users/.../.ssh/authorized_keys: No such file` | Your Mac expanded `~` before sending the command. Wrap VM commands in `bash -lc "..."` or use `/home/ubuntu/.ssh/authorized_keys`. |
| `missing required scope 'read:org'` on `gh auth login` | Edit the bot's classic PAT on GitHub and add **`read:org`** alongside **`repo`**, then re-run `gh auth login --with-token`. |
| `t3: command not found` | Add `~/.local/bin` to `PATH` (`export PATH="$HOME/.local/bin:$PATH"` and append to `~/.bashrc`). |
| `corepack enable` → `EACCES: permission denied` | Run `sudo corepack enable && sudo corepack prepare pnpm@latest --activate`. |
| `localhost:8080` blank, but `192.168.252.2:8080` works | Verify `LocalForward 8080 127.0.0.1:8080` via `ssh -G claude-box \| grep -i localforward`, reconnect SSH, and open `http://127.0.0.1:8080/` or `http://[::1]:8080/`. |
| `Address already in use` when testing `-L 8080:...` | Another `ssh claude-box` session is already open and holding the forwards. Close it first or use it directly. |

### After a Laptop Restart
Multipass VMs do **not** auto-start on reboot. Bring it back up manually:

```bash
multipass start claude-box
multipass list   # verify Running & check if the IPv4 changed
ssh claude-box   # re-establishes port forwards (3773, 5173, 4173, 8080)
