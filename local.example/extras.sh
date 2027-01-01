#!/usr/bin/env bash
# Your own setup commands. Runs inside the VM after the standard setup, each time
# you run host/setup.sh on the Mac, so keep it safe to re-run.
# For plain apt or npm packages, use the lists in local/config.sh instead.
set -euo pipefail

# Git identity for commits made in the VM
# git config --global user.name  "<bot-username>"
# git config --global user.email "<bot-email-or-noreply>"
