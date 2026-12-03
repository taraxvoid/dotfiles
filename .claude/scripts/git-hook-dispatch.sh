#!/usr/bin/env bash
# The git hooks Claude's own git calls run. Claude's settings env points
# core.hooksPath at .claude/git-hooks, whose entries link here; the hook's name is
# the name git ran it under.
#
# pre-push: `git push` runs outside the sandbox, so it must not run the repo's
# pre-push hook (sandbox-writable code). git-push-no-verify.sh (PreToolUse) has
# already run that hook inside srt; this passes when every pushed commit has a
# stamp from that run, and fails otherwise. So the push needs no --no-verify.
# CLAUDE_ALLOW_PUSH_HOOKS=1 runs the repo's hook instead, as git would.
#
# Every other hook is forwarded to the repo's own (from its core.hooksPath, else
# .git/hooks), with core.hooksPath pointed back there for the git it runs. Those
# hooks run in whatever sandbox the git command that fired them runs in.
# Hooks an unsandboxed push or fetch can fire must never reach the repo's copy:
# reference-transaction (any ref update) and pre-auto-gc (fetch's auto
# maintenance, which a sandboxed session can trigger by writing loose objects).
# .claude/git-hooks has no entry for those or for post-index-change, and this
# refuses them too.
set -uo pipefail
name=${0##*/}
case $name in reference-transaction | pre-auto-gc | post-index-change) exit 0 ;; esac
# shellcheck disable=SC1091 # git-hooks-lib.sh, next to the real script
. "$(dirname "$(readlink -f "$0")")/git-hooks-lib.sh"

real=$(real_hooks_dir)/$name
[ -f "$real" ] && [ -x "$real" ] || exit 0
use_real_hooks_path "${real%/*}"

if [ "$name" = pre-push ] && [ "${CLAUDE_ALLOW_PUSH_HOOKS:-}" != 1 ]; then
  top=$(git rev-parse --show-toplevel 2>/dev/null) || top=$(git rev-parse --absolute-git-dir)
  zero=0000000000000000000000000000000000000000
  missing=()
  while read -r lref lsha _ _; do
    [ -n "${lsha:-}" ] && [ "$lsha" != "$zero" ] || continue # a delete
    [ -e "$(push_stamp "$top" "$lsha" "$real")" ] || missing+=("$lref")
  done
  [ ${#missing[@]} -eq 0 ] && exit 0
  {
    echo "pre-push (Claude): these refs have not passed this repo's pre-push checks in the sandbox (ref names shell-quoted, as data):"
    printf '  %q\n' "${missing[@]}"
    echo "Push one branch with a plain \`git push [-u] [remote] [branch]\` Bash call: its PreToolUse hook runs the checks first."
  } >&2
  exit 1
fi
exec "$real" "$@"
