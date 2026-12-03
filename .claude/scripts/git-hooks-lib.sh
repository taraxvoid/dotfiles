#!/usr/bin/env bash
# Shared by git-push-no-verify.sh (PreToolUse on `git push`) and
# git-hook-dispatch.sh (the hooks git runs for Claude's own git calls). Sourced,
# not run.
#
# Claude's settings env adds a GIT_CONFIG_* entry setting core.hooksPath to
# .claude/git-hooks in the dotfiles checkout (sandbox denyWrite), so every git
# that Claude starts runs the dispatcher instead of the repo's hooks. The
# dispatcher forwards to the repo's hook, except pre-push: that one only checks
# that git-push-no-verify.sh already ran it sandboxed and it passed (a stamp).

# the dispatcher's hooks dir, next to this script's real location
CLAUDE_GIT_HOOKS_DIR=$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")/../git-hooks" 2>/dev/null && pwd -P)

# real_hooks_dir: the repo's own hooks dir, ignoring command-line config (where
# the dispatcher's override lives). Run inside the repo.
real_hooks_dir() {
  local hooks base
  hooks=$(git config --show-scope --type=path --get-all core.hooksPath 2>/dev/null |
    awk -F '\t' '$1 != "command" { v = substr($0, length($1) + 2) } END { print v }')
  if [ -z "$hooks" ]; then
    printf '%s/hooks\n' "$(git rev-parse --path-format=absolute --git-common-dir)"
    return
  fi
  case $hooks in
    /*) printf '%s\n' "$hooks" ;;
    *) # relative to where hooks run: the worktree top, or the git dir if bare
      base=$(git rev-parse --show-toplevel 2>/dev/null) || base=$(git rev-parse --absolute-git-dir)
      printf '%s/%s\n' "$base" "$hooks" ;;
  esac
}

# hooks_override_active: true when git here would run the dispatcher's hooks
hooks_override_active() {
  local hooks
  [ -n "$CLAUDE_GIT_HOOKS_DIR" ] || return 1
  hooks=$(git config --type=path core.hooksPath 2>/dev/null) || return 1
  [ "$(cd "$hooks" 2>/dev/null && pwd -P)" = "$CLAUDE_GIT_HOOKS_DIR" ]
}

# use_real_hooks_path <dir>: export one more GIT_CONFIG_* entry pointing
# core.hooksPath back at the repo's own hooks, for a real hook (lefthook) and the
# git it runs. The last entry wins.
use_real_hooks_path() {
  local n=${GIT_CONFIG_COUNT:-0}
  export "GIT_CONFIG_KEY_$n=core.hooksPath" "GIT_CONFIG_VALUE_$n=$1" "GIT_CONFIG_COUNT=$((n + 1))"
}

# push_stamp <top> <sha> <hook file>: the file that records that <sha> passed the
# repo's pre-push hook, sandboxed. Keyed by the hook's content and the lefthook
# tags skipped, so a changed hook or a different LEFTHOOK_EXCLUDE checks again.
# CLAUDE_PUSH_CHECK_DIR (default ~/.cache/claude-push-checks) is outside the
# sandbox's write reach.
push_exclude() { printf '%s\n' "${LEFTHOOK_EXCLUDE:+$LEFTHOOK_EXCLUDE,}ci"; }
push_stamp() {
  local dir=${CLAUDE_PUSH_CHECK_DIR:-$HOME/.cache/claude-push-checks}
  printf '%s/%s\n' "$dir" "$(printf '%s\n' "$1" "$2" "$(git hash-object "$3")" "$(push_exclude)" | git hash-object --stdin)"
}
