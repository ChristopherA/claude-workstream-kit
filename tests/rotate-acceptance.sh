#!/bin/sh
# Offline acceptance test for `workstream-rewrite.py rotate`: the
# extract skill's Move 3b by script, with the three checks the hand
# rotation of 2026-09-04 passed while losing content. Builds a git
# fixture and tags it. Cases: the L6 case, a dropped intake-channel
# note cited as "the note below" by the surviving critical-path
# paragraph, refused; the L7 case, a criterion citing a Learnings
# count while the Learnings section rotates out, reported with both
# figures and refused without --allow-stale-claims; a clean rotation
# writes and the three counts hold; the tag absent, exit 1 before any
# write under --write, while a dry run computes the same verdict, says
# TAG ABSENT and makes no ref; a file whose open lines are wrapped, refused as
# non-conforming; a reference from ANOTHER workstream's live content to
# a leaving Decision, refused, and the same re-pointed at the tag,
# allowed; a second run changes nothing. The removed side is asserted
# throughout. The Backlog head is lifted from the corpus.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-rewrite.py"
RECORD="$KIT_DIR/.claude/scripts/workstream-record.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-rotate-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

cd "$T"
git init -q -b main
git config user.email fixture@example.invalid
git config user.name Fixture
git config commit.gpgsign false
git config tag.gpgsign false
git config tag.forceSignAnnotated false
mkdir -p .state/workstreams/maintain/kit .state/workstreams/feature/other
W=.state/workstreams/maintain/kit/workstream.md
O=.state/workstreams/feature/other/workstream.md

write_fixture() { # <with-note: yes|no>
{
  cat <<'FIX'
---
name: kit
type: maintain
status: active
---
## Purpose
The kit's never-closing maintenance workstream. Done means kit
maintenance has moved to a dedicated home.

## Backlog

**Critical path.** Order only, by design (D80): status and
measurements live on the #G-QG gate line, which every gate updates.
Triage of new arrivals runs in parallel over both inboxes (the
intake-channel note below); no cadence rule (D47).

FIX
  if [ "$1" = yes ]; then
    cat <<'FIX'
**The intake-channel note.** The kit worktree has its own
`.state/handoffs/` and nothing watches it, so triage covers BOTH
inboxes (one handoff sat there unseen and became #QG-84).

FIX
  fi
  cat <<'FIX'
### Observed Kit Gaps (QG)
- [x] #QG-1: an evaluation, DECIDED 2026-01-01 (D1), built and released
- [x] #QG-2: another, DECIDED 2026-01-02 (D2)
- [ ] #QG-3: an open evaluation, reasoning in D3
- [ ] #G-QG: USER CHECKPOINT -- approve kit changes; the queue is one item

### Done phase (DP)
- [x] #DP-1: the only task of a finished phase

## Decisions
### D1 (2026-01-01): Shipped and uncited
Reasoning that only a done task cites.

### D2 (2026-01-02): Shipped, cited by another workstream
Reasoning the other workstream's open task still names.

### D3 (2026-01-03): Cited by the open task
Reasoning a live task cites.

### D47 (2026-01-04): No cadence rule
Cited by the critical path.

### D80 (2026-01-05): Order only
Cited by the critical path.

## Learnings
- L1 (2026-01-01): A terminal insight. APPLIED 2026-01-02 to docs/x.md.
- L2 (2026-01-01): A second terminal insight. ROUTED 2026-01-02 to #QG-3.
- L3 (2026-01-01): Tracked work. QUEUED 2026-01-02 for #QG-3.

## Open Questions
- ~~OQ-1: Resolved question.~~ RESOLVED 2026-01-01 via #QG-1.
- OQ-2: Still open, resolve at #QG-3.
- OQ-3: ~~Resolved in place, the rule's form?~~ RESOLVED 2026-01-01 via #QG-1: it leaves.

## Deletion Criteria
- [ ] kit maintenance has moved to a dedicated home
- [ ] STANDING: every Learning reached a terminal disposition, 2 of 2 Learnings terminal at the last re-check -- HOLDS 2026-01-01
- [ ] STANDING: both inboxes empty -- HOLDS 2026-01-01
- [ ] STANDING: no orphaned Learnings; the span (L1 to L3) is at ws/kit-2026-02-02, re-checked 2026-01-03; the queue's 2 inboxes are swept at every session, each of which also re-reads the Learnings -- HOLDS 2026-01-03

## Analysis -- reusable protocol
A section the kit does not know, carried verbatim.
FIX
} > "$W"
}
write_fixture yes
cat > "$O" <<'FIX'
---
name: other
type: feature
status: active
---
## Backlog
- [ ] #OT-1: builds on D2 in maintain/kit, the shipped decision

## Decisions
### D1 (2026-01-01): Other's own
Reasoning.
FIX
git add -A && git commit -q -m "before rotation"
git tag -a ws/kit-2026-02-02 -m "rotation"
cp "$W" "$T/original.md"

echo "== The tag must exist"
rc=0; python3 "$SCRIPT" rotate "$W" --tag ws/kit-2099-01-01 --write --date 2026-02-02 >/dev/null 2>"$T/e.txt" || rc=$?
check "an absent tag: exit 1 naming the tag, file unchanged" '[ "$rc" -eq 1 ] && grep -q "ws/kit-2099-01-01" "$T/e.txt" && cmp -s "$W" "$T/original.md"'
# A dry run needs no tag: with the same name's ref deleted, the verdict
# the present tag gets (here the refusals of the L6 case below), a TAG
# ABSENT line, and no ref made; the tag is then remade where it was.
rc_t=0; python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-02-02 --date 2026-02-02 >"$T/dt-o.txt" 2>"$T/dt-e.txt" || rc_t=$?
git tag -d ws/kit-2026-02-02 >/dev/null
rc_a=0; python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-02-02 --date 2026-02-02 >"$T/da-o.txt" 2>"$T/da-e.txt" || rc_a=$?
made=$(git tag -l ws/kit-2026-02-02)
git tag -a ws/kit-2026-02-02 -m "rotation"
check "an absent tag on a dry run: the verdict the present tag gets (exit $rc_t, the same refusal lines), TAG ABSENT naming it, no ref made, file unchanged" \
  '[ "$rc_a" -eq "$rc_t" ] && grep -q "^TAG ABSENT ws/kit-2026-02-02: a dry run only" "$T/da-o.txt" && ! grep -q "does not exist" "$T/da-e.txt" && [ "$(grep "cites leaving" "$T/da-e.txt")" = "$(grep "cites leaving" "$T/dt-e.txt")" ] && [ "$(grep -c "cites leaving" "$T/dt-e.txt")" -gt 0 ] && [ -z "$made" ] && ! grep -q "TAG ABSENT" "$T/dt-o.txt" && cmp -s "$W" "$T/original.md"'

echo "== The L6 case: a dropped note the surviving critical path cites"
rc=0; python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-02-02 --write --date 2026-02-02 >"$T/o.txt" 2>"$T/e.txt" || rc=$?
check "refused (exit 1), naming the surviving critical-path line and the leaving paragraph" \
  '[ "$rc" -eq 1 ] && grep -q "intake-channel note" "$T/e.txt" && grep -q "leaving paragraph" "$T/e.txt" && cmp -s "$W" "$T/original.md"'
check "the same run also names the other workstream's live reference to leaving D2" 'grep -q "feature/other/workstream.md.*leaving decision .D2." "$T/e.txt"'
# The phrase "the intake-channel note" starts on the line ending "(the"
# and wraps; the citing line is where the match STARTS.
CP_LINE=$(grep -n 'both inboxes (the$' "$W" | cut -d: -f1)
CP_BLOCK=$(grep -n '^\*\*Critical path' "$W" | cut -d: -f1)
check "the surviving-text hit cites the citing line and the block's first line as they sit ON DISK (the Rotated paragraph would shift them by two), and the header says so" \
  'grep -q "kit/workstream.md:$CP_LINE (block $CP_BLOCK, surviving text) cites leaving paragraph" "$T/e.txt" && grep -q "index the files on disk" "$T/e.txt" && [ "$CP_LINE" -eq "$((CP_BLOCK + 2))" ]'

echo "== --keep carries the note; the other workstream's D2 reference still refuses"
rc=0; python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-02-02 --write --date 2026-02-02 --keep "intake-channel note" >"$T/o.txt" 2>"$T/e.txt" || rc=$?
check "refused for D2 alone (exit 1), the note no longer named" \
  '[ "$rc" -eq 1 ] && grep -q "leaving decision .D2." "$T/e.txt" && ! grep -q "leaving paragraph" "$T/e.txt" && cmp -s "$W" "$T/original.md"'
# Re-point the other workstream's reference at the tag: the reference is no longer a hit.
sed -i.bak 's|builds on D2 in maintain/kit, the shipped decision|builds on D2 at ws/kit-2026-02-02, the shipped decision|' "$O" && rm -f "$O.bak"
git add -A && git commit -q -m "re-point"

echo "== The L7 case: a carried criterion's count the rotation makes false"
rc=0; python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-02-02 --write --date 2026-02-02 --keep "intake-channel note" >"$T/o.txt" 2>"$T/e.txt" || rc=$?
check "refused (exit 1): STALE CLAIM names learnings_terminal 2 claimed, now 0, with the criterion sentence" \
  '[ "$rc" -eq 1 ] && grep -q "STALE CLAIM.*learnings_terminal 2 claimed, now 0.*2 of 2 Learnings terminal" "$T/o.txt" && grep -q "allow-stale-claims" "$T/e.txt" && cmp -s "$W" "$T/original.md"'
check "no false claim from a date's -03 or -02, the span (L1 to L3), the tag, or a 2 far from the noun Learnings (learnings 3->1 and terminal 2->0 in the same run): exactly one STALE CLAIM line" \
  '[ "$(grep -c "^STALE CLAIM" "$T/o.txt")" = 1 ] && ! grep -q "STALE CLAIM.*no orphaned Learnings" "$T/o.txt"'

echo "== Dry run with --allow-stale-claims reports and writes nothing"
OUT=$(python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-02-02 --date 2026-02-02 --keep "intake-channel note" --allow-stale-claims)
check "dry run reports the drops and the carried counts, file unchanged" \
  'printf "%s" "$OUT" | grep -q "^rotate: dropped decision=2, learning=2, open question=2, task=3 open=2 gates=1 standing=3" && ! printf "%s" "$OUT" | grep -q WRITTEN && cmp -s "$W" "$T/original.md"'

echo "== Write"
python3 "$RECORD" "$T" | jq '.workstreams[] | select(.path | endswith("kit/workstream.md"))' > "$T/rec-before.json"
OUT=$(python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-02-02 --write --date 2026-02-02 --keep "intake-channel note" --allow-stale-claims)
check "write reports WRITTEN" 'printf "%s" "$OUT" | grep -q WRITTEN'
check "the Rotated line is first under Purpose" \
  '[ "$(awk "/^## Purpose/{getline; print; exit}" "$W")" = "Rotated 2026-02-02; the record before it is at ws/kit-2026-02-02." ]'
check "removed side: the done tasks, the finished phase heading, D1, D2, L1, L2, OQ-1 and OQ-3 (resolved in place) are gone" \
  '! grep -q "#QG-1:" "$W" && ! grep -q "#QG-2:" "$W" && ! grep -q "#DP-1" "$W" && ! grep -q "^### Done phase" "$W" && ! grep -q "^### D1 " "$W" && ! grep -q "^### D2 " "$W" && ! grep -q "^- L1 " "$W" && ! grep -q "^- L2 " "$W" && ! grep -q "OQ-1" "$W" && ! grep -q "OQ-3" "$W"'
check "kept: the open task, the gate, the critical path, the kept note, D3, D47, D80, L3, OQ-2, the criteria, the Analysis section" \
  'grep -q "^- \[ \] #QG-3:" "$W" && grep -q "^- \[ \] #G-QG:" "$W" && grep -q "^\*\*Critical path" "$W" && grep -q "^\*\*The intake-channel note" "$W" && grep -q "^### D3 " "$W" && grep -q "^### D47 " "$W" && grep -q "^### D80 " "$W" && grep -q "^- L3 " "$W" && grep -q "^- OQ-2:" "$W" && grep -q "STANDING: both inboxes" "$W" && grep -q "^## Analysis" "$W" && grep -q "carried verbatim" "$W"'
python3 "$RECORD" "$T" | jq '.workstreams[] | select(.path | endswith("kit/workstream.md"))' > "$T/rec-after.json"
check "the record's open count, gate count and STANDING count are identical before and after (2, 1, 3)" \
  '[ "$(jq -r "\"\(.open_total) \(.open_gates | length) \(.deletion_criteria.standing)\"" "$T/rec-before.json")" = "2 1 3" ] && [ "$(jq -r "\"\(.open_total) \(.open_gates | length) \(.deletion_criteria.standing)\"" "$T/rec-after.json")" = "2 1 3" ]'
check "every open line's ID is present in the new file" \
  'for id in "#QG-3" "#G-QG"; do grep -q "^- \[ \] $id:" "$W" || exit 1; done'
check "the file shrank" '[ "$(wc -c < "$W")" -lt "$(wc -c < "$T/original.md")" ]'
check "the tag still resolves every dropped ID (git show at the tag holds D1)" 'git show ws/kit-2026-02-02:"$W" | grep -q "^### D1 "'
check "the Learnings numbering note heads the section: L1 to L2 at the tag, the next Learning L4 (L3 stays)" \
  '[ "$(awk "/^## Learnings/{getline; print; exit}" "$W")" = "Numbering continues from the rotation tags: L1 to L2 at" ] && grep -q "^ws/kit-2026-02-02; the next Learning is L4, and a citation to any L" "$W"'

echo "== A second run changes nothing"
cp "$W" "$T/after1.md"
git add -A && git commit -q -m "rotated"
OUT=$(python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-02-02 --write --date 2026-03-03 --keep "intake-channel note")
check "second run: dropped nothing, NO CHANGE, byte-identical, no second Rotated line" \
  'printf "%s" "$OUT" | grep -q "^rotate: dropped nothing" && printf "%s" "$OUT" | grep -q "NO CHANGE" && cmp -s "$W" "$T/after1.md" && [ "$(grep -c "^Rotated " "$W")" = 1 ]'

echo "== A second rotation folds the rotation paragraph and carries the numbering note"
# L4 goes under Learnings, after L3 (an append would land under the trailing Analysis section).
sed -i.bak 's|^- L3 (2026-01-01): Tracked work. QUEUED 2026-01-02 for #QG-3\.$|&\
- L4 (2026-03-01): A fourth terminal insight. APPLIED 2026-03-02 to docs/y.md.|' "$W" && rm -f "$W.bak"
git add -A && git commit -q -m "L4" && git tag -a ws/kit-2026-03-03 -m "rotation 2"
# The carried criterion's "2 of 2 Learnings" is a true stale claim again (2 Learnings -> 1), so the flag is passed as in the first rotation.
OUT=$(python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-03-03 --write --date 2026-03-03 --keep "intake-channel note" --allow-stale-claims)
check "second rotation: dropped learning=1 and WRITTEN" 'printf "%s" "$OUT" | grep -q "^rotate: dropped learning=1 " && printf "%s" "$OUT" | grep -q WRITTEN'
check "ONE rotation paragraph, first under Purpose, naming both tags newest first" \
  '[ "$(grep -c "^Rotated " "$W")" = 1 ] && [ "$(awk "/^## Purpose/{getline; print; exit}" "$W")" = "Rotated 2026-03-03; the record before it is at ws/kit-2026-03-03, and" ] && grep -q "^the records before that at ws/kit-2026-02-02, newest first\.$" "$W"'
check "the numbering note carries both ranges and the next number: L1 to L2 at the first tag, L4 at the second, next L5" \
  '[ "$(grep -c "^Numbering continues" "$W")" = 1 ] && sed -n "/^## Learnings/,/^- L3/p" "$W" | tr "\n" " " | grep -q "rotation tags: L1 to L2 at ws/kit-2026-02-02 and L4 at ws/kit-2026-03-03; the next Learning is L5, and a citation"'
git add -A && git commit -q -m "rotated twice"

echo "== A leaving run around a number an earlier rotation took is written as a list, and read back"
# The reported case: an earlier rotation took L<k>, the next wrote one
# range across it, claiming L<k> at two tags. Here L6 leaves
# first, L5 and L7 at the next tag, and a fifth rotation must carry the
# list form forward rather than its last run alone.
sed -i.bak 's|^- L3 (2026-01-01): Tracked work. QUEUED 2026-01-02 for #QG-3\.$|&\
- L5 (2026-04-01): A fifth insight. QUEUED 2026-04-01 for #QG-3.\
- L6 (2026-04-01): A sixth insight. APPLIED 2026-04-02 to docs/six.md.\
- L7 (2026-04-01): A seventh insight. QUEUED 2026-04-01 for #QG-3.|' "$W" && rm -f "$W.bak"
git add -A && git commit -q -m "L5 to L7" && git tag -a ws/kit-2026-04-04 -m "rotation 3"
python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-04-04 --write --date 2026-04-04 --keep "intake-channel note" --allow-stale-claims >/dev/null
git add -A && git commit -q -m "rotated three times"
sed -i.bak 's|^\(- L[57] (2026-04-01): A [a-z]* insight\.\) QUEUED 2026-04-01 for #QG-3\.$|\1 APPLIED 2026-05-01 to docs/later.md.|' "$W" && rm -f "$W.bak"
git add -A && git commit -q -m "L5 and L7 applied" && git tag -a ws/kit-2026-05-05 -m "rotation 4"
python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-05-05 --write --date 2026-05-05 --keep "intake-channel note" --allow-stale-claims >/dev/null
NOTE=$(sed -n "/^## Learnings/,/^- L3/p" "$W" | tr "\n" " ")
check "a leaving run around a number another tag holds is a list: L5 and L7 at the fourth tag, L6 still at the third, never L5 to L7" \
  'printf "%s" "$NOTE" | grep -q "L5 and L7 at ws/kit-2026-05-05" && printf "%s" "$NOTE" | grep -q "L6 at ws/kit-2026-04-04" && ! printf "%s" "$NOTE" | grep -q "L5 to L7"'
git add -A && git commit -q -m "rotated four times"
sed -i.bak 's|^- L3 (2026-01-01): Tracked work. QUEUED 2026-01-02 for #QG-3\.$|&\
- L8 (2026-06-01): An eighth insight. APPLIED 2026-06-02 to docs/eight.md.|' "$W" && rm -f "$W.bak"
git add -A && git commit -q -m "L8" && git tag -a ws/kit-2026-06-06 -m "rotation 5"
python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-06-06 --write --date 2026-06-06 --keep "intake-channel note" --allow-stale-claims >/dev/null
NOTE=$(sed -n "/^## Learnings/,/^- L3/p" "$W" | tr "\n" " ")
check "the next rotation reads the list form back: L5 and L7 still at the fourth tag, L8 at the fifth, next L9" \
  'printf "%s" "$NOTE" | grep -q "L5 and L7 at ws/kit-2026-05-05" && printf "%s" "$NOTE" | grep -q "L8 at ws/kit-2026-06-06" && printf "%s" "$NOTE" | grep -q "the next Learning is L9,"'
git add -A && git commit -q -m "rotated five times"

echo "== A non-conforming file (wrapped open line) is refused"
printf -- '- [ ] #QG-9: a new task wrapped against\nthe convention\n' >> "$W"
rc=0; python3 "$SCRIPT" rotate "$W" --tag ws/kit-2026-02-02 --write --date 2026-03-03 >/dev/null 2>"$T/e.txt" || rc=$?
check "exit 1 naming the continuation line, nothing written" '[ "$rc" -eq 1 ] && grep -q "non-conforming" "$T/e.txt" && grep -q "^the convention" "$W"'
git checkout -q -- "$W"

echo "== An ordinal is not a count: a numbered criterion does not block its own rotation"
# `Criterion 2 HOLDS: no Learning is orphaned.` is the form the template
# mints; on 0.11.1 its 2 was read as a Learnings count, the rotation was
# refused, and there was nothing to amend. The genuinely stale count in
# the same file must still refuse, so the check is fired both ways.
mkdir -p "$T/ord" && cd "$T/ord"
git init -q -b main && git config user.email fixture@example.invalid && git config user.name Fixture
git config commit.gpgsign false && git config tag.gpgsign false && git config tag.forceSignAnnotated false
mkdir -p .state/workstreams/maintain/o
OW=.state/workstreams/maintain/o/workstream.md
cat > "$OW" <<'FIX'
---
name: o
type: maintain
status: active
---
## Purpose
A fixture whose Learnings all leave at rotation.

## Backlog
### Build (OB)
- [ ] #OB-1: an open task

## Learnings
- L1 (2026-01-01): First insight. APPLIED 2026-01-02 to docs/a.md.
- L2 (2026-01-01): Second insight. APPLIED 2026-01-02 to docs/b.md.

## Deletion Criteria
- [ ] STANDING: Criterion 2 HOLDS: no Learning is orphaned.
- [ ] Criterion 3 holds while no Learning is left undispositioned in Phase 2.
FIX
git add -A && git commit -q -m fixture && git tag -a ws/o-2026-02-02 -m rotation
check "the rotation drops both Learnings (so a 2 read as their count WOULD be stale)" \
  'python3 "$SCRIPT" rotate "$OW" --tag ws/o-2026-02-02 --date 2026-02-02 --allow-stale-claims | grep -q "learning=2"'
rc=0; python3 "$SCRIPT" rotate "$OW" --tag ws/o-2026-02-02 --date 2026-02-02 >"$T/ord-o.txt" 2>"$T/ord-e.txt" || rc=$?
check "ordinals only: no STALE CLAIM and exit 0" '[ "$rc" -eq 0 ] && ! grep -q "STALE CLAIM" "$T/ord-o.txt"'
printf -- '- [ ] 2 Learnings remain to apply.\n' >> "$OW"
git add -A && git commit -q -m "a real count" && git tag -f -a ws/o-2026-02-02 -m rotation >/dev/null
rc=0; python3 "$SCRIPT" rotate "$OW" --tag ws/o-2026-02-02 --date 2026-02-02 >"$T/ord-o.txt" 2>"$T/ord-e.txt" || rc=$?
check "a genuine count in the same file still refuses (exit 1), and only that sentence is named" \
  '[ "$rc" -eq 1 ] && grep -q "STALE CLAIM.*2 Learnings remain" "$T/ord-o.txt" && ! grep -q "STALE CLAIM.*Criterion" "$T/ord-o.txt"'
cd "$T"

echo "== A Learning leaves WHOLE: its follow-on paragraphs go with it, and a marker in one counts"
# fold_blocks ends a block at a blank line. On 0.11.5 a terminal entry
# with an indented follow-on paragraph left that paragraph behind under
# the numbering note, and an entry whose only marker sat in a follow-on
# paragraph was read as open and kept.
mkdir -p "$T/tail" && cd "$T/tail"
git init -q -b main && git config user.email fixture@example.invalid && git config user.name Fixture
git config commit.gpgsign false && git config tag.gpgsign false && git config tag.forceSignAnnotated false
mkdir -p .state/workstreams/maintain/t
TW=.state/workstreams/maintain/t/workstream.md
cat > "$TW" <<'FIX'
---
name: t
type: maintain
status: active
---
## Purpose
A fixture whose Learnings run to several paragraphs.

## Backlog
### Build (TB)
- [ ] #TB-1: an open task

## Learnings
- L1 (2026-01-01): First insight. APPLIED 2026-01-02 to docs/a.md.

  A follow-on paragraph about the first.
- L2 (2026-01-01): Second insight. A middle sentence.

  APPLIED 2026-01-02 to docs/b.md.
- L3 (2026-01-01): Third insight, still open.

  A follow-on paragraph about the third.

## Deletion Criteria
- [ ] A condition.
FIX
git add -A && git commit -q -m fixture && git tag -a ws/t-2026-02-02 -m rotation
check "the fixture holds both follow-on paragraphs and the marker on its own line" \
  'grep -q "^  A follow-on paragraph about the first" "$TW" && grep -q "^  APPLIED 2026-01-02 to docs/b.md" "$TW"'
rc=0; python3 "$SCRIPT" rotate "$TW" --tag ws/t-2026-02-02 --date 2026-02-02 --write >"$T/tail-o.txt" 2>"$T/tail-e.txt" || rc=$?
check "the rotation writes and drops two Learnings, L1 and L2" \
  '[ "$rc" -eq 0 ] && grep -q "^rotate: dropped learning=2 " "$T/tail-o.txt"'
check "removed side: L1, L2, L1's follow-on paragraph and L2's marker paragraph are gone" \
  '! grep -q "^- L[12] " "$TW" && ! grep -q "about the first" "$TW" && ! grep -q "docs/b.md" "$TW"'
check "kept side: L3 and its own follow-on paragraph stay, in order" \
  'grep -A2 "^- L3 " "$TW" | grep -q "about the third"'
cd "$T"

echo "== Another workstream's own IDs under the same numbers do not refuse the rotation"
# IDs are per-workstream. On 0.11.1 a match on the bare ID in any other
# state file refused the run, so a workstream whose D1 was leaving was
# refused on every other workstream's own D1. A hit counts only when its
# home is this workstream: written after the ID, the one home its sentence
# names, or -- in ACTIVE.md -- the workstream ACTIVE.md points at.
mkdir -p "$T/home" && cd "$T/home"
git init -q -b main && git config user.email fixture@example.invalid && git config user.name Fixture
git config commit.gpgsign false && git config tag.gpgsign false && git config tag.forceSignAnnotated false
mkdir -p .state/workstreams/maintain/k .state/workstreams/project/p
KW=.state/workstreams/maintain/k/workstream.md
PW=.state/workstreams/project/p/workstream.md
cat > "$KW" <<'FIX'
---
name: k
type: maintain
status: active
---
## Purpose
The workstream being rotated.

## Backlog
### Build (KB)
- [ ] #KB-1: an open task citing nothing

## Decisions
### D1 (2026-01-01): The leaving decision
Spent, and cited by nothing here.
FIX
cat > "$PW" <<'FIX'
---
name: p
type: project
status: active
---
## Purpose
A neighbour with its own D1.

## Backlog
### Pass (PP)
- [ ] #PP-1: builds on D1 (our own first decision), cited bare.
- [ ] #PP-2: builds on D1 in project/p (the same decision, homed).
- [ ] #PP-3: compares D1 with the approach of feature/elsewhere.

## Decisions
### D1 (2026-01-01): The neighbour's own decision
Unrelated to maintain/k.
FIX
printf -- '---\nworkstream: project/p\ntask: none\n---\n## Now\nWorking under D1 (the neighbour decision).\n' > .state/ACTIVE.md
git add -A && git commit -q -m fixture && git tag -a ws/k-2026-02-02 -m rotation
rc=0; python3 "$SCRIPT" rotate "$KW" --tag ws/k-2026-02-02 --date 2026-02-02 >"$T/home-o.txt" 2>"$T/home-e.txt" || rc=$?
check "D1 is cited by nothing in its own file, so the rotation drops it" '[ "$(grep -c "D1" "$KW")" = 1 ]'
check "the neighbour's own D1s (bare, homed there, beside another home) and ACTIVE.md's (pointing at project/p) do not refuse: exit 0" \
  '[ "$rc" -eq 0 ] && ! grep -q "reference(s) to a leaving block" "$T/home-e.txt"'
check "the bare mentions are reported as home-less, not counted (#PP-1's line and ACTIVE.md)" \
  'grep -q "home-less mention" "$T/home-e.txt" && grep -q "project/p/workstream.md:[0-9]* bare .D1.*our own first decision" "$T/home-e.txt" && grep -q "ACTIVE.md:[0-9]* bare .D1." "$T/home-e.txt"'
# Vary one input each way: a citation homed in maintain/k refuses, the
# home beside the ID outranking another its sentence names, and so
# does a home-less one in ACTIVE.md once it points at maintain/k.
printf -- '- [ ] #PP-4: reuses D1 in maintain/k (the spent one), as feature/elsewhere does.\n' > "$T/pp4"
awk -v add="$(cat "$T/pp4")" '/^## Decisions$/ { print add; print "" } { print }' "$PW" > "$T/pw.tmp" && command mv "$T/pw.tmp" "$PW"
git add -A && git commit -q -m homed && git tag -f -a ws/k-2026-02-02 -m rotation >/dev/null
rc=0; python3 "$SCRIPT" rotate "$KW" --tag ws/k-2026-02-02 --date 2026-02-02 >"$T/home-o.txt" 2>"$T/home-e.txt" || rc=$?
check "D1 in maintain/k refuses (exit 1), naming that line only" \
  '[ "$rc" -eq 1 ] && grep -q "1 reference(s) to a leaving block" "$T/home-e.txt" && grep -q "D1 in maintain/k" "$T/home-e.txt"'
git checkout -q HEAD~1 -- "$PW"
sed -i.bak 's|^workstream: project/p$|workstream: maintain/k|' .state/ACTIVE.md && rm -f .state/ACTIVE.md.bak
git add -A && git commit -q -m pointer && git tag -f -a ws/k-2026-02-02 -m rotation >/dev/null
rc=0; python3 "$SCRIPT" rotate "$KW" --tag ws/k-2026-02-02 --date 2026-02-02 >"$T/home-o.txt" 2>"$T/home-e.txt" || rc=$?
check "ACTIVE.md pointing at maintain/k: its home-less D1 refuses (exit 1), cited at its line on disk (6)" \
  '[ "$rc" -eq 1 ] && grep -q "ACTIVE.md:6 (block 6, live content) cites leaving decision" "$T/home-e.txt"'
cd "$T"

echo "== Another workstream's ID, its home written right after it, does not refuse in the rotated file"
# The home beside an ID was read in other files only, so in the file being
# rotated `D2 in project/q` was refused as citing that file's own leaving
# D2, and the advice printed would have re-pointed a correct reference at
# the wrong tag. A home elsewhere in the sentence still refuses: it may be
# another ID's, and skipping on it would hide a real citation.
mkdir -p "$T/own/.state/workstreams/maintain/c" && cd "$T/own"
printf -- '---\nworkstream: none\ntask: none\n---\n## Now\nNothing.\n' > .state/ACTIVE.md
CW=.state/workstreams/maintain/c/workstream.md
# own_rotate <text>: writes the fixture with <text> in the surviving D1,
# dry-runs the rotation and leaves its status in $rc.
own_rotate() {
  cat > "$CW" <<FIX
---
name: c
type: maintain
status: active
---
## Purpose
The workstream being rotated.

## Backlog
### Work (QA)
- [ ] #QA-1: Apply D1 (where records go)

## Decisions
### D1 (2026-01-01): Where records go
Records stay here until the common store exists ($1).

### D2 (2026-01-02): The agenda order
Spec first.

## Learnings
- L2 (2026-01-02): Spent. APPLIED 2026-01-03 to README.md.
FIX
  rc=0; python3 "$SCRIPT" rotate "$CW" --tag ws/c-2026-02-02 --date 2026-02-02 >"$T/own-o.txt" 2>"$T/own-e.txt" || rc=$?
}
own_passes() { [ "$rc" -eq 0 ] && grep -q "decision=1" "$T/own-o.txt" && ! grep -q "cites leaving" "$T/own-e.txt"; }
own_refuses() { [ "$rc" -eq 1 ] && grep -q "1 reference(s) to a leaving block" "$T/own-e.txt" && grep -q "cites leaving decision .D2." "$T/own-e.txt"; }
own_rotate 'D2 in project/q, the store plan'
check "D2 in project/q does not refuse, and the file's own D2 leaves" own_passes
own_rotate 'D2
in `project/q`, the store plan'
check "nor does it wrapped between the ID and a home in backticks" own_passes
own_rotate 'D2 at ws/q-2026-01-15, the store plan'
check "nor at another workstream's tag" own_passes
own_rotate 'L2 in project/q, the store lesson'
check "nor a Learning so homed" own_passes
own_rotate 'D2 in project/q.'
check "nor with the home ending its sentence" own_passes
own_rotate 'the store plan of project q'
check "control: the project named in prose, no ID, passes" own_passes
own_rotate 'D2, the agenda'
check "control: a real citation of the leaving D2 refuses" own_refuses
own_rotate 'D2 in maintain/c, the agenda'
check "so does one homed in the rotated workstream itself" own_refuses
own_rotate 'D2, the agenda, as project/q reads it'
check "so does one whose sentence names another workstream further on" own_refuses
own_rotate 'D2 in project/q-
and-more, the agenda'
check "so does one whose home is cut at a line's hyphen, which may be this file's own name" own_refuses
own_rotate "D2 in project/q's README"
check "so does one that says where to act, in another workstream's file" own_refuses
own_rotate 'D2 and D5 in project/q, the store plan'
check "so does one ahead of another ID's home" own_refuses
check "and the refusal says how to write another workstream's ID" \
  'grep -q "where the ID is another workstream.s own, write that home right after it, .#ID in type/name (the gloss)., or name the record in words when it is in another project" "$T/own-e.txt"'
cd "$T"

echo "== A task whose own description opens with a leaving block's lead phrase is not a citation"
# A leaving block is also searched for by its lead phrase, its first five
# words. A sibling task that merely OPENS with the same words -- a gloss
# pass minted in two workstreams from one template -- shares the phrase
# without citing anything, and refused a real rotation with no
# re-pointing able to clear it. The phrase anywhere else still refuses.
mkdir -p "$T/sib" && cd "$T/sib"
git init -q -b main && git config user.email fixture@example.invalid && git config user.name Fixture
git config commit.gpgsign false && git config tag.gpgsign false && git config tag.forceSignAnnotated false
mkdir -p .state/workstreams/maintain/k .state/workstreams/project/p
KW=.state/workstreams/maintain/k/workstream.md
PW=.state/workstreams/project/p/workstream.md
cat > "$KW" <<'FIX'
---
name: k
type: maintain
status: active
---
## Purpose
The workstream being rotated.

## Backlog
### Build (KB)
- [x] #KB-1: Sweep the stale markers over this file, done long ago
- [ ] #KB-2: Sweep the stale markers over this file again, a second pass
FIX
cat > "$PW" <<'FIX'
---
name: p
type: project
status: active
---
## Purpose
A neighbour with a sibling task.

## Backlog
### Pass (PP)
- [ ] #PP-1: Sweep the stale markers over this file, the neighbour's own
FIX
printf -- '---\nworkstream: project/p\ntask: none\n---\n## Now\nNothing here.\n' > .state/ACTIVE.md
git add -A && git commit -q -m fixture && git tag -a ws/k-2026-02-02 -m rotation
check "fixture: #KB-1 leaves, and both siblings open with its five-word lead" \
  '[ "$(cat "$KW" "$PW" | grep -c "Sweep the stale markers over")" -eq 3 ]'
rc=0; python3 "$SCRIPT" rotate "$KW" --tag ws/k-2026-02-02 --date 2026-02-02 --write >"$T/sib-o.txt" 2>"$T/sib-e.txt" || rc=$?
check "the siblings in this file and the neighbour do not refuse: exit 0, #KB-1 gone, #KB-2 kept" \
  '[ "$rc" -eq 0 ] && ! grep -q "reference(s) to a leaving block" "$T/sib-e.txt" && ! grep -q "#KB-1" "$KW" && grep -q "^- \[ \] #KB-2" "$KW"'
git checkout -q -- "$KW"
printf -- '- [ ] #PP-2: follow up the earlier sweep the stale markers over this file left in maintain/k\n' >> "$PW"
git add -A && git commit -q -m citing && git tag -f -a ws/k-2026-02-02 -m rotation >/dev/null
rc=0; python3 "$SCRIPT" rotate "$KW" --tag ws/k-2026-02-02 --date 2026-02-02 >"$T/sib-o.txt" 2>"$T/sib-e.txt" || rc=$?
check "the phrase inside another task's description still refuses (exit 1), naming #PP-2's line only" \
  '[ "$rc" -eq 1 ] && grep -q "1 reference(s) to a leaving block" "$T/sib-e.txt" && grep -q "project/p/workstream.md:12 " "$T/sib-e.txt"'
# A sentence that repeats a leaving block's opening words without citing
# it could pass only by --keep, which keeps the done block in the file.
# --not-cited dismisses that phrase's matches, reported, and the block
# leaves; a phrase that is no leaving block's lead is refused, and an ID
# match is never dismissed.
rc=0; python3 "$SCRIPT" rotate "$KW" --tag ws/k-2026-02-02 --date 2026-02-02 --not-cited "sweep the stale markers over" --write >"$T/sib-o.txt" 2>"$T/sib-e.txt" || rc=$?
check "--not-cited on the phrase: exit 0, #KB-1 gone, one DISMISSED line naming #PP-2's line" \
  '[ "$rc" -eq 0 ] && ! grep -q "#KB-1" "$KW" && [ "$(grep -c "^DISMISSED " "$T/sib-o.txt")" -eq 1 ] && grep -q "^DISMISSED .*project/p/workstream.md:12 .*by --not-cited" "$T/sib-o.txt"'
git checkout -q -- "$KW"
rc=0; python3 "$SCRIPT" rotate "$KW" --tag ws/k-2026-02-02 --date 2026-02-02 --not-cited "the stale markers over this" >"$T/sib-o.txt" 2>"$T/sib-e.txt" || rc=$?
check "--not-cited on words that are no leaving block's lead: exit 2, naming them, file unchanged" \
  '[ "$rc" -eq 2 ] && grep -q "the stale markers over this" "$T/sib-e.txt" && git diff --quiet -- "$KW"'
printf -- '- [ ] #PP-3: re-check #KB-1 in maintain/k, the first sweep\n' >> "$PW"
git add -A && git commit -q -m "an ID citation" && git tag -f -a ws/k-2026-02-02 -m rotation >/dev/null
rc=0; python3 "$SCRIPT" rotate "$KW" --tag ws/k-2026-02-02 --date 2026-02-02 --not-cited "sweep the stale markers over" >"$T/sib-o.txt" 2>"$T/sib-e.txt" || rc=$?
check "an ID citation is not dismissed by --not-cited: exit 1, naming #PP-3's line" \
  '[ "$rc" -eq 1 ] && grep -q "project/p/workstream.md:13 .*cites leaving task .#KB-1." "$T/sib-e.txt" && grep -q "^DISMISSED .*workstream.md:12 " "$T/sib-o.txt"'
cd "$T"

echo "== A note under a task rides with it; a wrap is listed and the dry run still prices the rotation"
# The dry run meant to price a rotation printed only a count and
# refused, with no line numbers and no would-be result; and a dated
# note bullet under an OPEN task was read as a paragraph of its own and
# dropped at exit 0 while its task stayed.
mkdir -p "$T/notes" && cd "$T/notes"
git init -q -b main && git config user.email fixture@example.invalid && git config user.name Fixture
git config commit.gpgsign false && git config tag.gpgsign false && git config tag.forceSignAnnotated false
mkdir -p .state/workstreams/maintain/n
NW=.state/workstreams/maintain/n/workstream.md
cat > "$NW" <<'FIX'
---
name: n
type: maintain
status: active
---
## Purpose
A fixture whose tasks carry notes.

## Backlog
### Build (NB)
- [x] #NB-1: a done task
  - DONE 2026-02-01: its note bullet leaves with it.
- [ ] #NB-2: an open task with note bullets
  - Added 2026-02-02: a dated bullet that must stay.
  - DONE 2026-02-03, the first half: a partial note that must stay.
- [ ] #NB-3: an open task with an indented note
  BUILT 2026-02-04 at 0000000: a note paragraph,
  wrapped onto a second line that must stay.

## Deletion Criteria
- [ ] STANDING: Criterion 1 HOLDS 2026-02-05.
FIX
git add -A && git commit -q -m fixture && git tag -a ws/n-2026-03-03 -m rotation
rc=0; python3 "$SCRIPT" rotate "$NW" --tag ws/n-2026-03-03 --date 2026-03-03 --write >"$T/nt-o.txt" 2>"$T/nt-e.txt" || rc=$?
check "notes under open tasks are not wraps: exit 0, WRITTEN" '[ "$rc" -eq 0 ] && grep -q "^WRITTEN" "$T/nt-o.txt"'
check "both note bullets and the note paragraph stay under their tasks" \
  '[ "$(grep -A2 "^- \[ \] #NB-2" "$NW" | grep -c "must stay")" -eq 2 ] && [ "$(grep -A2 "^- \[ \] #NB-3" "$NW" | grep -c "BUILT\|must stay")" -eq 2 ]'
check "the done task leaves with its note bullet, counted as one task and no paragraph" \
  '! grep -q "leaves with it" "$NW" && grep -q "task=1" "$T/nt-o.txt" && ! grep -q "paragraph=" "$T/nt-o.txt"'
git checkout -q -- "$NW"
printf -- '- [ ] #NB-4: a task wrapped\nagainst the convention\n- [ ] #NB-5: a task whose indented line\n  wraps without a note opener\n' > "$T/wrap.txt"
python3 - "$NW" "$T/wrap.txt" <<'PY'
import sys
p, a = sys.argv[1], sys.argv[2]
t = open(p).read()
t = t.replace('\n\n## Deletion Criteria', '\n' + open(a).read().rstrip('\n') + '\n\n## Deletion Criteria', 1)
open(p, 'w').write(t)
PY
WRAP1=$(grep -n '^against the convention' "$NW" | cut -d: -f1)
WRAP2=$(grep -n '^  wraps without a note opener' "$NW" | cut -d: -f1)
rc=0; python3 "$SCRIPT" rotate "$NW" --tag ws/n-2026-03-03 --date 2026-03-03 >"$T/nt-o.txt" 2>"$T/nt-e.txt" || rc=$?
check "a dry run over two wraps: exit 1, each wrap listed by its line number, the notes not listed" \
  '[ "$rc" -eq 1 ] && grep -q "^  line $WRAP1: against the convention" "$T/nt-e.txt" && grep -q "^  line $WRAP2: wraps without" "$T/nt-e.txt" && grep -q "^workstream-rewrite.py: 2 continuation" "$T/nt-e.txt" && ! grep -q "must stay" "$T/nt-e.txt"'
check "the refused dry run still prints the would-be result: bytes before and after, the drop counts" \
  'grep -q "^rotate: dropped task=1 .* bytes [0-9]*->[0-9]*" "$T/nt-o.txt"'
rc=0; python3 "$SCRIPT" rotate "$NW" --tag ws/n-2026-03-03 --date 2026-03-03 --write >"$T/nt-o.txt" 2>"$T/nt-e.txt" || rc=$?
check "--write over the wraps refuses: exit 1, the file unchanged" \
  '[ "$rc" -eq 1 ] && grep -q "refusing to write" "$T/nt-e.txt" && grep -q "^- \[x\] #NB-1" "$NW" && ! grep -q "^WRITTEN" "$T/nt-o.txt"'
git checkout -q -- "$NW"
cd "$T"

echo "== A note below a blank line stays or leaves with its task"
# A note paragraph set off from its task by a blank line, and a note's
# second paragraph, were read as paragraphs of their own: a rotation
# kept the task and dropped them, exit 0.
mkdir -p "$T/bn" && cd "$T/bn"
git init -q -b main && git config user.email fixture@example.invalid && git config user.name Fixture
git config commit.gpgsign false && git config tag.gpgsign false && git config tag.forceSignAnnotated false
mkdir -p .state/workstreams/maintain/b
BW=.state/workstreams/maintain/b/workstream.md
cat > "$BW" <<'FIX'
---
name: b
type: maintain
status: active
---
## Purpose
A fixture whose notes sit below blank lines.

## Backlog
### Build (NB)
- [x] #NB-1: a done task nothing cites

      -- DONE 2026-02-01. its note leaves with it.
- [x] #NB-2: a done task a citation keeps
      -- DONE 2026-02-02. the first note paragraph,
      wrapped onto a second line that must stay.

      the second note paragraph must stay too.
- [ ] #NB-3: an open task

      PROGRESS 2026-02-03: a note below a blank line that must stay.

      - and a note bullet below another blank that must stay.
- [x] #NB-4: a done task followed by a paragraph that is not its note

A flush-left paragraph is not a note and leaves on its own.

## Deletion Criteria
- [ ] STANDING: Criterion 1 HOLDS 2026-02-05.
FIX
git add -A && git commit -q -m fixture && git tag -a ws/b-2026-03-03 -m rotation
python3 - "$BW" > "$T/bn-orig.txt" <<'PY'
import sys
L = open(sys.argv[1]).read().split('\n')
a = next(i for i, l in enumerate(L) if l.startswith('- [x] #NB-2'))
b = next(i for i, l in enumerate(L) if l.startswith('- [x] #NB-4'))
print('\n'.join(L[a:b]))
PY
rc=0; python3 "$SCRIPT" rotate "$BW" --tag ws/b-2026-03-03 --date 2026-03-03 --keep '] #NB-2:' --write >"$T/bn-o.txt" 2>"$T/bn-e.txt" || rc=$?
check "a rotation over notes below blank lines writes: exit 0, WRITTEN" '[ "$rc" -eq 0 ] && grep -q "^WRITTEN" "$T/bn-o.txt"'
check "the kept done task and the open task keep every note line and blank between, byte for byte" \
  'python3 - "$BW" "$T/bn-orig.txt" <<'"'"'PY'"'"'
import sys
t, want = open(sys.argv[1]).read(), open(sys.argv[2]).read().rstrip("\n")
sys.exit(0 if want in t else 1)
PY'
check "the uncited done task leaves with its note, and the flush-left paragraph leaves alone" \
  '! grep -q "its note leaves with it" "$BW" && ! grep -q "NB-1" "$BW" && ! grep -q "flush-left paragraph" "$BW" && grep -q "paragraph=1" "$T/bn-o.txt"'
cd "$T"

echo "== An HTML comment is never a citation"
# The Learnings template comment names L1; a leaving L1 refused on it,
# the comment was re-pointed and the tag froze the mangled copy.
mkdir -p "$T/cm" && cd "$T/cm"
git init -q -b main
git config user.email fixture@example.invalid
git config user.name Fixture
git config commit.gpgsign false
mkdir -p .state/workstreams/maintain/c
CW=.state/workstreams/maintain/c/workstream.md
cat > "$CW" <<'FIX'
---
name: c
type: maintain
status: active
---
## Purpose
A fixture whose Learnings keep the template comment.

## Backlog
### Build (CM)
- [ ] #CM-1: open

## Learnings
<!-- - L1 (YYYY-MM-DD): insight -- integration target: <destination>. -->
- L1 (2026-02-01): a spent insight. APPLIED 2026-02-02 to README.
FIX
git add -A && git commit -q -m fixture
rc=0; python3 "$SCRIPT" rotate "$CW" --tag ws/c-2026-03-03 --date 2026-03-03 >"$T/cm-o.txt" 2>"$T/cm-e.txt" || rc=$?
check "a leaving L1 named only inside an HTML comment: no reference, exit 0" \
  '[ "$rc" -eq 0 ] && ! grep -q "reference(s) to a leaving block" "$T/cm-e.txt" && grep -q "dropped learning=1" "$T/cm-o.txt"'
printf -- '- [ ] #CM-2: open, building on L1\n' > "$T/cm-add.txt"
python3 - "$CW" "$T/cm-add.txt" <<'PY'
import sys
p, a = sys.argv[1], sys.argv[2]
t = open(p).read()
t = t.replace('- [ ] #CM-1: open\n', '- [ ] #CM-1: open\n' + open(a).read(), 1)
open(p, 'w').write(t)
PY
rc=0; python3 "$SCRIPT" rotate "$CW" --tag ws/c-2026-03-03 --date 2026-03-03 >"$T/cm-o.txt" 2>"$T/cm-e.txt" || rc=$?
check "the same L1 cited in prose still refuses, and the refusal names the one re-point form" \
  '[ "$rc" -eq 1 ] && grep -q "cites leaving learning .L1." "$T/cm-e.txt" && grep -q "re-point a citing sentence as .#ID at ws/c-2026-03-03 (the gloss)." "$T/cm-e.txt"'
cd "$T"

echo "== Usage"
rc=0; python3 "$SCRIPT" rotate "$W" >/dev/null 2>&1 || rc=$?
check "rotate without --tag: exit 2" '[ "$rc" -eq 2 ]'

echo
if [ "$RESULT" -eq 0 ]; then echo "ROTATE ACCEPTANCE: ALL CHECKS PASS"; else echo "ROTATE ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
