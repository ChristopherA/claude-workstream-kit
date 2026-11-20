#!/bin/sh
# Offline acceptance test for the misplaced-marker report. A disposition
# marker counts only at the start of its sentence or clause with a date
# in the sentence, so one written mid-sentence -- `the fix is APPLIED
# <date> in <hash>` -- meets the rule's letter while the entry scores as
# undispositioned. `record` lists such words under
# learnings.misplaced_markers and `fires` names them; a genuine mention,
# a counted marker, a reopened entry and a struck marker are not listed.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-record.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-marker-test.XXXXXX")
O=$(mktemp -d "${TMPDIR:-/tmp}/ws-marker-out.XXXXXX")
RESULT=0
trap 'rm -rf "$T" "$O"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

cd "$T"
git init -q -b main
git config user.email fixture@example.invalid
git config user.name Fixture
git config commit.gpgsign false
mkdir -p .state/workstreams/feature/mk
cat > .state/workstreams/feature/mk/workstream.md <<'FIX'
---
name: mk
type: feature
status: active
created: 2026-01-01
---
## Purpose
Purpose.

## Backlog
### Phase (QM)
- [ ] #QM-1: a task

## Decisions

## Learnings
- L1 (2026-01-01): An insight; the fix is APPLIED 2026-01-02 in abc1234.
- L2 (2026-01-01): Another insight -- integration target: f.md; APPLIED 2026-01-02 in abc1234.
- L3 (2026-01-01): A counted one. APPLIED 2026-01-02 to f.md.
- L4 (2026-01-01): A mention. On 2026-01-02 the review asked was this already DONE and found it was not.
- L5 (2026-01-01): A reopened one. APPLIED 2026-01-02 to f.md. EXTENDED 2026-01-03: a further case.
- L6 (2026-01-01): A struck one; ~~the fix is APPLIED 2026-01-02 in abc1234~~ retracted.
- L7 (2026-01-01): A wrapped one, its marker on the continuation; the
  fix is QUEUED 2026-01-02 on the build task.
- L8 (2026-01-01): A re-check. RE-VERIFIED 2026-01-02 and still held on purpose.

## Open Questions

## Deletion Criteria
FIX
git add -A && git commit -q -m fixture

python3 "$SCRIPT" record "$T" > "$O/record.json" 2>/dev/null
L='.workstreams[0].learnings'
mm() { jq -r "[$L.misplaced_markers[] | \"\\(.id) \\(.word)\"] | join(\",\")" "$O/record.json"; }

echo "== record"
check "the record carries a misplaced_markers list" '[ "$(jq -r "$L.misplaced_markers | type" "$O/record.json")" = array ]'
check "the dated mid-sentence markers are listed, wrapped continuation included" '[ "$(mm)" = "L1 APPLIED,L2 APPLIED,L7 QUEUED" ]'
check "every entry but the counted one is undispositioned, the struck one included" '[ "$(jq -r "$L.undispositioned | length" "$O/record.json")" = 7 ]'
check "the sentence-start marker counts and is not listed" '[ "$(jq -r "$L.terminal" "$O/record.json")" = 1 ]'
check "a mention whose date sits elsewhere is not listed" '! mm | grep -q "L4"'
check "a reopened entry with its markers in place is not listed" '! mm | grep -q "L5"'
check "a struck marker is not listed" '! mm | grep -q "L6"'
check "a marker word inside a hyphenated word is not listed" '! mm | grep -q "L8"'
check "each listing carries the sentence it sits in" '[ "$(jq -r "$L.misplaced_markers[0].sentence" "$O/record.json")" = "L1 (2026-01-01): An insight; the fix is APPLIED 2026-01-02 in abc1234." ]'

echo "== fires"
python3 "$SCRIPT" fires "$T" > "$O/fires.txt" 2>/dev/null || true
check "fires names the probable misplaced markers" 'grep -q "probable misplaced disposition markers L1 APPLIED, L2 APPLIED, L7 QUEUED" "$O/fires.txt"'
check "fires still counts the undispositioned Learnings" 'grep -q "undispositioned Learnings 7" "$O/fires.txt"'

check "the run wrote nothing (git status clean)" '[ -z "$(git status --porcelain)" ]'

echo
if [ "$RESULT" -eq 0 ]; then echo "MARKER POSITION ACCEPTANCE: ALL CHECKS PASS"; else echo "MARKER POSITION ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
