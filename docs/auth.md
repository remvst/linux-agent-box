# Manual Authentication Steps

These steps require interactive input and must be done inside the VM after
running `host/setup.sh`.

```bash
ssh claude-box
```

## 1. GitHub CLI

**Obtain a token for the bot account:**

1. Sign in to GitHub as the bot account.
2. Go to **Settings → Developer settings → Personal access tokens → Tokens (classic)**.
3. Click **Generate new token (classic)**.
4. Set a name (e.g. `claude-box`), expiration (30–90 days), and select these scopes:
   - **`repo`** (full repo access)
   - **`read:org`** (under *admin:org*)
5. Click **Generate token** and copy the `ghp_...` value immediately — it won't be shown again.

Paste the token when prompted below, then press Enter and Ctrl-D:

```bash
gh auth login --with-token
gh auth setup-git      # configures git to use gh as a credential helper
gh auth status         # verify: should show your bot account
```

> If you see `missing required scope`, edit the PAT on GitHub and add `read:org`
> under *admin:org*, then re-run the two commands above.

## 2. Git identity

Skip this if you set `GIT_USER_NAME` and `GIT_USER_EMAIL` in `local/config.sh`
before running setup. Otherwise, set them there and re-run `bash host/setup.sh`
on the **Mac host**, or run this in the VM:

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

## 5. Clone private repos

If `GIT_REPOS` in `local/config.sh` lists private repos, re-run setup on the
**Mac host** now that the VM has GitHub access:

```bash
bash host/setup.sh
```

## 6. Verify everything

On the **Mac host**, with an active `ssh claude-box` session in another
terminal (to keep the port-forwards alive):

```bash
bash scripts/check.sh
```

All checks should pass.
