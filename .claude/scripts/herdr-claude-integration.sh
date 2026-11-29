#!/usr/bin/env bash
# herdr-claude-integration.sh
# Install herdr's Claude integration (hook script plus hooks in ~/.claude/settings.json)
# so herdr can see Claude's state. Does nothing when herdr is not installed, and
# skips the install when `herdr integration status` already reports claude as
# current, so re-running is safe and a herdr upgrade that bumps the hook version
# is picked up.
set -euo pipefail

command -v herdr >/dev/null 2>&1 || { echo "herdr not installed, skipping Claude integration"; exit 0; }

# capture first: `grep -q` exiting early can SIGPIPE herdr, which pipefail turns into "not current"
status=$(herdr integration status 2>/dev/null || true)
if grep -q '^claude: current' <<<"$status"; then
  echo "herdr Claude integration already current"
  exit 0
fi

herdr integration install claude
