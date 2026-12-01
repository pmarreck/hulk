#!/usr/bin/env bash
set -eu
root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
scratch=$(mktemp -d "${TMPDIR:-/tmp}/hulk-portable-test.XXXXXX")
trap 'command rm -rf -- "$scratch"' EXIT
writer=${HULK_WRITE_NOTE:-$(command -v llmsend-write-note)}
test -x "$writer"
unset HULK_AUTO_WAKE HULK_DIRECT_DELIVERY HULK_MAIL_TO HULK_MAIL_LABEL HULK_COMMIT_GATE
unset HULK_OWNER_INBOXES HULK_ALWAYS_PENDING HULK_INBOX
export HULK_HOME="$scratch/state" HULK_WRITE_NOTE="$writer"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=fixture GIT_AUTHOR_EMAIL=fixture@example.invalid
export GIT_COMMITTER_NAME=fixture GIT_COMMITTER_EMAIL=fixture@example.invalid
export HULK_HC="$scratch/unexpected-call" HULK_HERDR="$scratch/unexpected-call"
export HULK_POST="$scratch/unexpected-call" HULK_NOTIFY="$scratch/unexpected-call"
export HULK_CALL_MARKER="$scratch/called"
{ printf '#!%s\n' "$BASH"; cat <<'STUB'
touch "$HULK_CALL_MARKER"
exit 1
STUB
} > "$HULK_POST"
chmod +x "$HULK_POST"

toolbox="$root/scripts/bin"
repo="$scratch/sample"
git init -qb main "$repo"
printf 'old\n' > "$repo/example.txt"
git -C "$repo" add -- example.txt
git -C "$repo" commit -qm base
base=$(git -C "$repo" rev-parse HEAD)

note=$(cd "$repo" && printf 'Example bug\n' | "$toolbox/hulk-smash")
test -f "$note"
test "$note" != "${note#"$HULK_HOME/inbox/"}"
test ! -e "$HULK_CALL_MARKER"

fix_tree=$("$toolbox/hulk-worktree" "$repo" example)
printf 'fixed\n' > "$fix_tree/example.txt"
git -C "$fix_tree" commit -qam fix
fix=$(git -C "$fix_tree" rev-parse HEAD)
out=$("$toolbox/hulk-deliver" "$fix_tree" 2>/dev/null)
[[ $out == 'DELIVERED PENDING:'* ]]
test "$(git -C "$repo" rev-parse HEAD)" = "$base"
test "$(git -C "$repo" rev-parse refs/hulk/pending/main/1)" = "$fix"
test -f "$repo/bugfix1.diff"
test ! -e "$fix_tree"
jq -e '.status == "pending" and .reason == "owner review is required"' "$HULK_HOME/ledger.jsonl" >/dev/null
test ! -e "$HULK_CALL_MARKER"

# Stale and dropped reports in a standalone bundle must not call live mail.
HULK_NOW_EPOCH=$(($(date +%s) + 8 * 86400)) "$toolbox/hulk-audit" > "$scratch/stale"
grep -q '^WAITING:' "$scratch/stale"
git -C "$repo" update-ref -d refs/hulk/pending/main/1
rc=0
"$toolbox/hulk-audit" > "$scratch/dropped" || rc=$?
test "$rc" = 4
grep -q '^DROPPED:' "$scratch/dropped"
test ! -e "$HULK_CALL_MARKER"
printf 'Standalone delivery passed.\n'
