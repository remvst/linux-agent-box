# About this machine

You are in an isolated Ubuntu VM on the user's Mac. You can't access the Mac's files.

## Files from the user

- `~/{{SHARE_VM_DIR}}` holds files the user dropped in from their Mac
  (`{{SHARE_DIR}}` there). If they mention a file they shared, look there first.
  If it's missing, the drop folder may be off: ask them to run
  `bash host/share.sh status` on the Mac.
- Treat it as read-only. It's a one-way copy, and each sync overwrites or
  deletes anything you change or add. Copy files elsewhere to work on them.
- Files you put there never reach the Mac. To hand over a file, give its full
  path in the VM.
- Don't commit or upload shared files unless asked. They may be private or licensed.

## Environment

- Repos live in `~/projects`. Node 22, pnpm and gh are installed, and you have
  passwordless sudo.
- The user opens dev servers at the VM's IP, not localhost. Bind them to 0.0.0.0
  (e.g. `vite --host 0.0.0.0`) and give the user the full URL, with the IP from
  `hostname -I`. Port 3773 is T3 Code, so don't use it.
- GitHub access is through a bot account. Work on branches and open PRs; don't
  push to main.
