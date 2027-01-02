# claude-box

An isolated Ubuntu VM (`claude-box`) running **T3 Code** and **Claude Code**,
set up via Multipass on macOS with zero host disk mounts and repo-scoped GitHub
access through a dedicated bot account.

---

## Quick start

### 0. Configure

Optional. Your customizations go in `local/`, which git ignores, so they never
show up in your history or conflict when you pull. Start from the templates:

```bash
cp -R local.example local
```

Every file in it is optional:

- `local/config.sh`: overrides for the defaults in [`config.sh`](config.sh) (VM
  name and resources, drop folder...), git repos to clone, and extra apt and npm
  packages.
- `local/extras.sh`: your own commands, such as setting the git identity. Runs in
  the VM after the standard setup on every `host/setup.sh`, so keep it safe to
  re-run.
- `local/agent-instructions.md`: added to the end of the
  [standard instructions](vm/agent-instructions.md) Claude Code gets about the VM.

Git doesn't back up `local/`. To version it, make it its own private repo or a
symlink to a folder elsewhere.

### 1. Set up

Run on the Mac:

```bash
bash host/setup.sh
```

This creates the VM and sets up SSH access, installs the tooling (Node 22, pnpm,
gh, Claude Code, T3 Code), installs the agent instructions, and turns on the
[drop folder](#sharing-files-with-the-vm). It also clones the repos you list in
`local/config.sh`; private ones need step 2 first, then a re-run.

**Re-run the same command to apply changes** after pulling this repo or editing
`local/`. A few things to know:

- New Claude Code sessions pick up changed agent instructions.
- Existing clones are left untouched, and removing a repo or package from a list
  doesn't delete it from the VM.
- If `VM_CPUS`, `VM_MEMORY` or `VM_DISK` changed, it offers to resize the VM,
  which restarts it and ends everything running in it. The disk can only grow.
- Swap size only applies when the VM is first created.

New T3 Code threads default to their own git worktree. To change this, use
T3 Code's settings.

### 2. Authenticate

SSH in and follow [`docs/auth.md`](docs/auth.md):

```bash
ssh claude-box
```

### 3. Health check

Run from the Mac host (keep an `ssh claude-box` session open in another
terminal to hold the port forwards):

```bash
bash scripts/check.sh
```

---

## Daily use

| Task | Command |
| :--- | :--- |
| Start the box after a reboot | `bash scripts/start.sh` |
| Re-sync IP and forwarded ports only (no SSH) | `bash scripts/update-ip.sh` |
| Health check | `bash scripts/check.sh` |
| Apply changes to this repo | `bash host/setup.sh` |
| Check the drop folder | `bash host/share.sh status` |
| Open T3 Code to your home network | `bash host/lan.sh on` ([guide](docs/lan.md)) |
| Stop VM (keep data, free RAM) | `bash host/suspend.sh` |
| Tear down the VM | `bash host/teardown.sh` |
| Pair T3 Code (first time or re-pair) | `bash scripts/pair.sh` |

---

## Sharing files with the VM

Anything you put in `~/agent-share` on the Mac is copied to `~/share` in the VM
within a few seconds. A background job on the Mac pushes the copies over SSH, so
the VM has no access to the host folder and there is still no disk mount.

- The copy mirrors the host folder: deleting a file on the Mac deletes it in the
  VM, and anything the VM changes or adds in `~/share` is overwritten or removed
  by a later sync. Do work elsewhere in the VM.
- Symlinks are skipped.
- The VM can read everything you drop and has internet access: leave out secrets.

To turn it off or change the folders, set `SHARE_ENABLED` or `SHARE_DIR` in
`local/config.sh` and re-run `bash host/setup.sh`.

---

## Repository layout

```
config.sh              # default settings (override them in local/config.sh)
local/                 # your customizations, ignored by git
local.example/         # templates for local/
t3.json                # T3 Code settings for this repo (new threads use a worktree)
host/
  setup.sh             # Mac: set up or update everything (safe to re-run)
  steps/               # Mac: the steps run by setup.sh
    vm.sh              #   install Multipass, create or start the VM
    resize.sh          #   offer to resize the VM if its configured size changed
    ssh.sh             #   SSH key, known hosts, ~/.ssh/config
    tooling.sh         #   run vm/setup.sh and the extras in the VM
    instructions.sh    #   install the agent instructions in the VM
  lib.sh               # Mac: config + helpers shared by setup.sh and its steps
  share.sh             # Mac: one-way drop folder, on/off/status
  share-sync.sh        # Mac: background sync job installed by share.sh
  lan.sh               # Mac: T3 Code over HTTPS on the local network, on/off/status/pair
  suspend.sh           # Mac: stop VM (keep data, release RAM); resume with scripts/start.sh
  teardown.sh          # Mac: stop + delete VM, clean ~/.ssh/config
vm/
  setup.sh             # VM:  install all tooling + swap
  agent-instructions.md # what Claude Code is told about the VM
  extras.sh            # VM:  install APT_PACKAGES and NPM_GLOBALS
  repos.sh             # VM:  clone GIT_REPOS into ~/projects, add them to T3 Code
scripts/
  start.sh             # start VM + sync IP + ssh in
  update-ip.sh         # sync VM IP + forwarded ports in ~/.ssh/config
  check.sh             # health check: SSH, ports, tooling, branch protection
  pair.sh              # generate T3 Code pairing URL and open it in the browser
docs/
  lan.md               # using T3 Code from other devices on your network
  auth.md              # manual auth steps (gh, git, Claude Code, T3 pair)
```

---

## Ports

- **Dev servers:** open them at the VM's IP, e.g. `http://<VM IP>:5173`. They must
  listen on `0.0.0.0`, which the agent instructions ask for. Get the IP with
  `multipass info claude-box`.
- **T3 Code:** `http://localhost:3773` on the Mac, while an SSH session is open.

To forward more ports to the Mac's localhost, or none, set `FORWARDED_PORTS` in
`local/config.sh` and re-run `bash host/setup.sh`. This replaces same-port
`LocalForward` lines in the VM's `~/.ssh/config` block, so add ports to the
setting rather than to that file.

---

## Troubleshooting

| Symptom | Fix |
| :--- | :--- |
| `Host key verification failed` | `ssh-keygen -R "$VM_IP" && ssh-keyscan -H "$VM_IP" >> ~/.ssh/known_hosts` |
| IP changed after restart | `bash scripts/update-ip.sh` |
| `t3: command not found` | `export PATH="$HOME/.local/bin:$PATH"` (and add to `~/.bashrc`) |
| `corepack enable` → `EACCES` | `sudo corepack enable && sudo corepack prepare pnpm@latest --activate` |
| Port check fails | Ensure `ssh claude-box` is open in another terminal to hold the forwards |
| `missing required scope 'read:org'` | Edit the bot's PAT on GitHub → add `read:org` → re-run `gh auth login --with-token` |
| Multipass VM doesn't auto-start | Multipass VMs are stopped on reboot — run `bash scripts/start.sh` |
