# Manual Authentication Steps

These steps require interactive input and must be done inside the VM after
running `vm/setup.sh`.

```bash
ssh claude-box
```

## 1. GitHub CLI

Paste your `ghp_...` bot token when prompted, then press Enter and Ctrl-D:

```bash
gh auth login --with-token
gh auth setup-git      # configures git to use gh as a credential helper
gh auth status         # verify: should show your bot account
```

> The token needs the **`repo`** and **`read:org`** scopes.
> If you see `missing required scope`, edit the PAT on GitHub and add `read:org`
> under *admin:org*, then re-run the two commands above.

## 2. Git identity

```bash
git config --global user.name  "<bot-username>"
git config --global user.email "<bot-email-or-noreply>"
```

## 3. Claude Code

```bash
claude auth login
claude -p "Reply with OK"   # smoke-test
```

## 4. T3 Code pairing

```bash
t3 pair --label laptop
```

Open the printed URL in your host browser.

## 5. Verify everything

Back on the **Mac host**, with an active `ssh claude-box` session in another
terminal (to keep the port-forwards alive):

```bash
bash scripts/check.sh
```

All checks should pass.
