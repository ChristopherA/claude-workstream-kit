#!/bin/sh
# Acceptance test for keeping a Claude Code session worktree out of the
# upgrade's stash and commit. Claude Code keeps a session's own git
# worktree under .claude/worktrees/, and the upgrade skill runs
# `git stash push -u` and `git add -A -- .claude`: uncovered, the stash
# takes a live worktree and the add stages it as an embedded repository,
# a gitlink in the upgrade commit. The installer now adds worktrees/ to
# .claude/.gitignore when the target's ignores miss it, once, on a line
# of its own. Pure shell -- no Claude session. Run from anywhere:
#   sh tests/worktrees-acceptance.sh
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
RESULT=0
check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
covered() { git -C "$1" check-ignore -q --no-index "$2"; }
newrepo() {
  mkdir -p "$1"
  git -C "$1" init -q
  git -C "$1" config user.email t@example.invalid
  git -C "$1" config user.name T
  git -C "$1" config commit.gpgsign false
}
snapshot() { git -C "$1" add -A && git -C "$1" commit -q -m "$2"; }

echo "== An uncovered git target"
P="$WORK/plain"
newrepo "$P"
check "fixture: the target's ignores do not cover .claude/worktrees/" \
  "! covered \"$P\" .claude/worktrees/w/f"
rc=0; "$KIT_DIR/install.sh" --dry-run "$P" >"$WORK/dry.txt" 2>&1 || rc=$?
check "the dry run reports the worktrees/ line and writes nothing" \
  "grep -q '^  + .claude/.gitignore  (would ignore worktrees/' \"$WORK/dry.txt\" && [ ! -e \"$P/.claude/.gitignore\" ]"
"$KIT_DIR/install.sh" "$P" >"$WORK/run1.txt" 2>&1
check "the install adds worktrees/ to .claude/.gitignore and says so" \
  "grep -qx 'worktrees/' \"$P/.claude/.gitignore\" && grep -q 'added worktrees/ to .claude/.gitignore' \"$WORK/run1.txt\""
check "a session worktree's files are now ignored, and nothing outside .claude/ is" \
  "covered \"$P\" .claude/worktrees/w/f && ! covered \"$P\" worktrees/w/f"
snapshot "$P" install
git -C "$P" worktree add -q --detach "$P/.claude/worktrees/w"
printf 'live\n' > "$P/.claude/worktrees/w/f"
printf 'edit\n' > "$P/notes.txt"
git -C "$P" stash push -q -u -m pre-kit-upgrade >"$WORK/stash.out" 2>&1 || true
check "the upgrade's 'git stash push -u' leaves a session worktree in place" \
  "[ -f \"$P/.claude/worktrees/w/f\" ] && [ ! -e \"$P/notes.txt\" ]"
git -C "$P" stash pop -q >/dev/null 2>&1 || true
git -C "$P" add -A -- .claude 2>"$WORK/add.err" || true
check "the upgrade's 'git add -A -- .claude' stages no session worktree" \
  "! git -C \"$P\" diff --cached --name-only | grep -q worktrees && ! grep -q 'embedded git repository' \"$WORK/add.err\""
cp "$P/.claude/.gitignore" "$WORK/gi1"
"$KIT_DIR/install.sh" "$P" >"$WORK/run2.txt" 2>&1
check "a re-install leaves .claude/.gitignore byte-identical (append once)" \
  "cmp -s \"$P/.claude/.gitignore\" \"$WORK/gi1\" && ! grep -q 'added worktrees/' \"$WORK/run2.txt\""

echo "== A target whose .claude/.gitignore ends without a newline"
O="$WORK/own"
newrepo "$O"
mkdir -p "$O/.claude"
printf 'local-notes/' > "$O/.claude/.gitignore"
"$KIT_DIR/install.sh" "$O" >"$WORK/o.txt" 2>&1
check "the target's last line stays whole and worktrees/ gets a line of its own" \
  "grep -qx 'local-notes/' \"$O/.claude/.gitignore\" && grep -qx 'worktrees/' \"$O/.claude/.gitignore\""

echo "== A target whose own ignores already cover the path"
C="$WORK/covered"
newrepo "$C"
printf '.claude/worktrees/\n' > "$C/.gitignore"
"$KIT_DIR/install.sh" "$C" >"$WORK/c.txt" 2>&1
check "no worktrees/ line is added" \
  "! grep -qsx 'worktrees/' \"$C/.claude/.gitignore\" && ! grep -q 'added worktrees/' \"$WORK/c.txt\""

echo
if [ "$RESULT" -eq 0 ]; then echo "WORKTREES ACCEPTANCE: ALL CHECKS PASS"; else echo "WORKTREES ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
