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
# So this forwards only an allowlist: hooks fired by commands that run sandboxed
# (commit, merge, rebase, checkout, am, send-email), plus pre-push, which never
# forwards. Anything else (those, post-index-change, any hook git adds later)
# exits 0 without running the repo's copy. .claude/git-hooks has an entry for
# each allowed name only.
set -uo pipefail
name=${0##*/}
case $name in
  applypatch-msg | pre-applypatch | post-applypatch | pre-commit | pre-merge-commit | \
    prepare-commit-msg | commit-msg | post-commit | pre-rebase | post-checkout | \
    post-merge | post-rewrite | sendemail-validate | pre-push) ;;
  *) exit 0 ;;
esac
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
