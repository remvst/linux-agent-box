# claude-box

An isolated Ubuntu VM (`claude-box`) running **T3 Code** and **Claude Code**,
set up via Multipass on macOS with zero host disk mounts and repo-scoped GitHub
access through a dedicated bot account.

---

## Quick start

### 0. Configure

Edit [`config.sh`](config.sh) to set the VM name, resources, and swap size
before running anything else.

### 1. Host setup (Mac)

Creates the VM, injects your SSH key, and writes the `~/.ssh/config` block:

```bash
bash host/setup.sh
```

### 2. VM setup

Installs Node 22, pnpm, gh, Claude Code, and T3 Code inside the VM:

```bash
cat config.sh vm/setup.sh | ssh claude-box bash
```

New T3 Code threads default to their own git worktree. To change this, use
T3 Code's settings.

### 2a. Optional extras

Uncomment packages in [`vm/extras.sh`](vm/extras.sh), then:

```bash
cat config.sh vm/extras.sh | ssh claude-box bash
```

### 2b. Agent instructions

Tells Claude Code about the VM: the drop folder, forwarded ports and GitHub
rules. Edit [`vm/agent-instructions.md`](vm/agent-instructions.md) to add your
own, then run from the Mac (again after any change):

```bash
bash host/instructions.sh
```

### 3. Authenticate

SSH in and follow [`docs/auth.md`](docs/auth.md):

```bash
ssh claude-box
```

### 4. Health check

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
| Re-sync IP only (no SSH) | `bash scripts/update-ip.sh` |
| Health check | `bash scripts/check.sh` |
| Install extra packages | edit `vm/extras.sh`, then `cat config.sh vm/extras.sh \| ssh claude-box bash` |
| Turn the drop folder on / off | `bash host/share.sh on` / `off` |
| Check the drop folder | `bash host/share.sh status` |
| Update agent instructions | edit `vm/agent-instructions.md`, then `bash host/instructions.sh` |
| Tear down the VM | `bash host/teardown.sh` |
| Pair T3 Code (first time or re-pair) | `bash scripts/pair.sh` |

---

## Sharing files with the VM

```bash
bash host/share.sh on
```

Anything you put in `~/agent-share` on the Mac is copied to `~/share` in the VM
within a few seconds. A background job on the Mac pushes the copies over SSH, so
the VM has no access to the host folder and there is still no disk mount.

- The copy mirrors the host folder: deleting a file on the Mac deletes it in the
  VM, and anything the VM changes or adds in `~/share` is overwritten or removed
  by a later sync. Do work elsewhere in the VM.
- Symlinks are skipped.
- The VM can read everything you drop and has internet access: leave out secrets.

Folder paths are set in [`config.sh`](config.sh); re-run `on` after changing them.

---

## Repository layout

```
config.sh              # tuneable variables (VM name, CPUs, RAM, disk, swap, ports)
t3.json                # T3 Code settings for this repo (new threads use a worktree)
host/
  setup.sh             # Mac: create VM, inject SSH key, write ~/.ssh/config
  share.sh             # Mac: one-way drop folder, on/off/status
  share-sync.sh        # Mac: background sync job installed by share.sh
  instructions.sh      # Mac: install agent instructions in the VM
  teardown.sh          # Mac: stop + delete VM, clean ~/.ssh/config
vm/
  setup.sh             # VM:  install all tooling + swap
  agent-instructions.md # what Claude Code is told about the VM
  extras.sh            # VM:  optional extra packages (edit & uncomment)
scripts/
  start.sh             # start VM + sync IP + ssh in
  update-ip.sh         # sync VM IP in ~/.ssh/config (after restart)
  check.sh             # health check: SSH, ports, tooling, branch protection
  pair.sh              # generate T3 Code pairing URL and open it in the browser
docs/
  auth.md              # manual auth steps (gh, git, Claude Code, T3 pair)
```

---

## Ports forwarded

| Port | Service |
| ---: | :------ |
| 3773 | T3 Code web UI |
| 5173 | Vite dev server |
| 4173 | Vite preview |
| 8080 | General / app server |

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
