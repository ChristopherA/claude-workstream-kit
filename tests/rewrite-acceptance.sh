#!/bin/sh
# Offline acceptance test for `workstream-rewrite.py records` and
# `decisions`: the two shipped condensation moves under their new names,
# each fired red-then-green with the dry run, the idempotence of a
# second run, the structure fingerprint and the failure exits asserted;
# plus the removed-side checks every rewrite's suite carries (the
# dropped paragraph is absent, the count a surviving line states is
# re-derived after) and the non-conforming fixture (an indented
# sub-task, a suffixed phase heading, a wrapped open line) reported as
# untouched. The shim's own suite (condense-acceptance.sh) covers the
# old name.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-rewrite.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-rewrite-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

W="$T/workstream.md"
LONG="a record that accreted while it was open: the evaluation, its three options, the build notes and the audit, all of which the completion note need not carry"
{
  cat <<'FIX'
---
name: fixture
type: maintain
status: active
---
## Purpose
A fixture.

## Backlog
### Build (BD) -- the heading carries a suffix, as real files do
FIX
  printf -- '- [x] #BD-1: Decide the widget shape. Evaluate (do NOT pre-decide): (i) round; (ii) square. DECIDED 2026-01-02 (D2) (i): round, because %s %s. Built at commit abc1234, mirrored as 1bbfbd74 in the other repo, 1234567 bytes moved, and released 2026-01-03.\n' "$LONG" "$LONG"
  cat <<'FIX'
- [x] #BD-2: a short done task, DONE 2026-01-01
FIX
  printf -- '- [x] #BD-5: The installer closes an upgrade with first-install wording -- `Done. Commit the new files, then run /workstream-create.` -- on a stamped target. DONE 2026-02-02 at commit 0ab12cd: %s %s.\n' "$LONG" "$LONG"
  printf -- '- [x] #BD-4: An inventory task whose markers ran in order. VERIFIED 2026-08-21 against the tree. HAZARD FOUND 2026-08-21 in the second file. DONE 2026-08-22 at commit fedcb98. CORRECTED 2026-08-22 (the hazard). The other project fixed its side at commit 9ab0123 of 2026-07-02, mentioned last: %s.\n' "$LONG"
  cat <<'FIX'
- [ ] #BD-3: an open task wrapped against the convention, with a
second line
  - [ ] #BD-3a: an indented sub-task
- [ ] #G-BD: USER CHECKPOINT -- the build gate; four Decisions stand

## Decisions
### D4 (2026-01-04): Already one paragraph, written first
One paragraph only: at the condensed form before any run.

### D3 (2026-01-03): Third, written second
The reasoning paragraph of the third decision, hard-wrapped over
two lines.

A second paragraph with the options weighed and rejected, which a
condensation drops.

### D1 (2026-01-01): First
The first decision's reasoning.

Its second paragraph.

### D2 (2026-01-02): Second, stays whole
The second decision's reasoning.

Its second paragraph, which must survive because D2 is not named.

## Learnings
- L1 (2026-01-01): an insight. APPLIED 2026-01-02 to a file.

## Archive
### Inventory (QV) -- moved 2026-01-05
FIX
  printf -- '- [x] #QV-1: Inventory the payload. DONE 2026-01-04 at commit 5ee0aaf, with the full listing kept here: %s %s.\n' "$LONG" "$LONG"
  cat <<'FIX'
- [x] #QV-2: a short archived record, DONE 2026-01-04
FIX
} > "$W"
cp "$W" "$T/original.md"
# --release resolves against the repository holding the file: a tag and a commit.
git -C "$T" init -q -b main
git -C "$T" config user.email fixture@example.invalid
git -C "$T" config user.name Fixture
git -C "$T" config commit.gpgsign false
git -C "$T" config tag.gpgsign false
git -C "$T" -c tag.forceSignAnnotated=false add -A && git -C "$T" commit -q -m fixture
# A short hash made only of digits is never a commit to the condenser
# (SHA_RE: "never a bare number"), so a fixture commit that drew one
# made every check citing $SHA fail about one run in 27. Re-make the
# commit until its short hash holds a letter.
n=0
while git -C "$T" rev-parse --short HEAD | grep -qE '^[0-9]+$'; do
  n=$((n + 1))
  git -C "$T" commit -q --amend -m "fixture $n"
done
git -C "$T" -c tag.forceSignAnnotated=false tag -a v0.1.0 -m release
SHA=$(git -C "$T" rev-parse --short HEAD)
fp() { grep -E '^#{1,6} ' "$1" | sort; grep -oE '^ *- \[[ x]\] #[A-Za-z]+-[0-9]+' "$1"; }
fp "$W" > "$T/fp-before.txt"

echo "== records: dry run, write, idempotence"
OUT=$(python3 "$SCRIPT" records "$W" --date 2026-05-05)
check "dry run reports condensed=4 (three in the Backlog, one under Archive), both sections' line counts, and leaves the file byte-identical" \
  "printf '%s' \"\$OUT\" | grep -q '^condensed=4 .*backlog_lines [0-9]*->[0-9]* archive_lines [0-9]*->[0-9]*' && ! printf '%s' \"\$OUT\" | grep -q WRITTEN && cmp -s \"\$W\" \"\$T/original.md\""
check "dry run prints one entry line per condensed record in the report shape: ID, bytes before->after, the condensed line" \
  "printf '%s' \"\$OUT\" | grep -qE '^#BD-1 [0-9]+->[0-9]+: - \\[x\\] #BD-1: Decide the widget shape\\.' && [ \"\$(printf '%s\\n' \"\$OUT\" | grep -cE '^#[A-Z]+-[0-9]+ [0-9]+->[0-9]+: ')\" = 4 ]"
check "the entry line's byte figures are the fixture line's length and the note's" \
  "[ \"\$(printf '%s\\n' \"\$OUT\" | sed -n 's/^#BD-1 \\([0-9]*\\)->.*/\\1/p')\" = \"\$(grep '^- \\[x\\] #BD-1' \"\$W\" | tr -d '\\n' | wc -c | tr -d ' ')\" ]"
OUT=$(python3 "$SCRIPT" records "$W" --write --date 2026-05-05)
check "write reports condensed=4 and WRITTEN" "printf '%s' \"\$OUT\" | grep -q '^condensed=4 ' && printf '%s' \"\$OUT\" | grep -q WRITTEN"
check "#BD-5 keeps its whole first sentence past the full stop inside the backtick span" \
  "grep '^- \\[x\\] #BD-5' \"\$W\" | grep -q 'then run /workstream-create\.. -- on a stamped target\. DONE 2026-02-02; at commit 0ab12cd\. Condensed 2026-05-05 at extract'"
check "#QV-1 under Archive condenses to the note form with its commit; #QV-2 and the Archive heading are byte-identical" \
  "[ \"\$(grep '^- \\[x\\] #QV-1' \"\$W\" | wc -c)\" -lt 400 ] && grep '^- \\[x\\] #QV-1' \"\$W\" | grep -q 'DONE 2026-01-04; at commit 5ee0aaf, with the full listing kept here. Condensed 2026-05-05 at extract' && grep -qF -- '- [x] #QV-2: a short archived record, DONE 2026-01-04' \"\$W\" && grep -qF '### Inventory (QV) -- moved 2026-01-05' \"\$W\""
check "#BD-1 fits the completion-note form, keeps status, the date of the status word's OWN sentence (not the later release date), Decision, its unresolved hashes in their clause, and the dated marker" \
  "[ \"\$(grep '^- \\[x\\] #BD-1' \"\$W\" | wc -c)\" -lt 400 ] && grep '^- \\[x\\] #BD-1' \"\$W\" | grep -q 'DECIDED 2026-01-02; reasoning in D2; Built at commit abc1234, mirrored as 1bbfbd74 in the other repo, 1234567 bytes moved, and released 2026-01-03. Condensed 2026-05-05 at extract'"
check "#BD-4 pairs the last status word with its own sentence's date (DONE 2026-08-22), never the block's last date (2026-07-02), and keeps both commits" \
  "grep '^- \\[x\\] #BD-4' \"\$W\" | grep -q 'DONE 2026-08-22; at commit fedcb98; The other project fixed its side at commit 9ab0123 of 2026-07-02, mentioned last. Condensed 2026-05-05 at extract'"
check "the eight-character hash in another repo is kept verbatim, never listed as a commit here, and the seven-digit number is not taken for one" \
  "grep '^- \\[x\\] #BD-1' \"\$W\" | grep -q '1bbfbd74' && ! grep '^- \\[x\\] #BD-1' \"\$W\" | grep -q 'commits ' && printf '%s' \"\$OUT\" | grep '^#BD-1 ' | grep -qF 'kept in its clause: abc1234, 1bbfbd74]'"
check "removed side: the evaluation prose is gone from the file" "! grep -q 'do NOT pre-decide' \"\$W\""
check "#BD-2, the wrapped #BD-3, the indented #BD-3a and the gate are byte-identical" \
  "grep -qF -- '- [x] #BD-2: a short done task, DONE 2026-01-01' \"\$W\" && grep -q '^second line\$' \"\$W\" && grep -qF -- '  - [ ] #BD-3a: an indented sub-task' \"\$W\" && grep -qF -- '- [ ] #G-BD: USER CHECKPOINT -- the build gate; four Decisions stand' \"\$W\""
fp "$W" > "$T/fp-after.txt"
check "headings and checkbox IDs/states identical before and after" "cmp -s \"\$T/fp-before.txt\" \"\$T/fp-after.txt\""
cp "$W" "$T/after1.md"
OUT=$(python3 "$SCRIPT" records "$W" --write --date 2026-06-06)
check "a second run reports condensed=0, NO CHANGE, and keeps the first run's date" \
  "printf '%s' \"\$OUT\" | grep -q '^condensed=0 ' && printf '%s' \"\$OUT\" | grep -q 'NO CHANGE' && cmp -s \"\$W\" \"\$T/after1.md\" && ! grep -q 'Condensed 2026-06-06' \"\$W\""

echo "== decisions: dry run, write, reorder, idempotence, the count a surviving line states"
OUT=$(python3 "$SCRIPT" decisions "$W" --decisions D1,D3 --release v0.1.0 --date 2026-05-05)
check "dry run reports decisions_condensed=2 reordered=yes and writes nothing" \
  "printf '%s' \"\$OUT\" | grep -q 'decisions_condensed=2 .*reordered=yes' && cmp -s \"\$W\" \"\$T/after1.md\""
check "decisions dry run prints the same entry shape: D3 and D1, bytes before->after, the heading" \
  "printf '%s' \"\$OUT\" | grep -qE '^D3 [0-9]+->[0-9]+: ### D3 ' && printf '%s' \"\$OUT\" | grep -qE '^D1 [0-9]+->[0-9]+: ### D1 ' && [ \"\$(printf '%s\\n' \"\$OUT\" | grep -cE '^D[0-9]+ [0-9]+->[0-9]+: ')\" = 2 ]"
OUT=$(python3 "$SCRIPT" decisions "$W" --write --decisions D1,D3 --release v0.1.0 --date 2026-05-05)
check "write reports decisions_condensed=2 and WRITTEN" "printf '%s' \"\$OUT\" | grep -q 'decisions_condensed=2' && printf '%s' \"\$OUT\" | grep -q WRITTEN"
check "Decisions now run D4, D3, D2, D1: the section ran mostly newest-first (D4 D3 D1 D2), so it keeps that direction" "[ \"\$(grep -E '^### D[0-9]+' \"\$W\" | cut -d' ' -f2 | tr '\\n' ' ')\" = 'D4 D3 D2 D1 ' ]"
check "D3 keeps its heading and wrapped reasoning, then names the release" \
  "grep -A3 '^### D3 ' \"\$W\" | grep -q 'hard-wrapped over' && grep -A3 '^### D3 ' \"\$W\" | grep -q 'Shipped in v0.1.0. Condensed 2026-05-05 at extract'"
check "removed side: D3's and D1's second paragraphs are gone, D2's survives" \
  "! grep -q 'options weighed and rejected' \"\$W\" && ! grep -q '^Its second paragraph\\.\$' \"\$W\" && grep -q 'must survive because D2 is not named' \"\$W\""
check "the gate line's count (four Decisions) is still true after the move: four headings remain" \
  "[ \"\$(grep -c '^### D' \"\$W\")\" = 4 ] && grep -q 'four Decisions stand' \"\$W\""
check "the tasks are untouched by a decisions run" "grep -qF -- '- [x] #BD-2: a short done task, DONE 2026-01-01' \"\$W\""
fp "$W" > "$T/fp-after2.txt"
check "headings (as a multiset) and checkboxes identical after the move" "cmp -s \"\$T/fp-before.txt\" \"\$T/fp-after2.txt\""
cp "$W" "$T/after2.md"
OUT=$(python3 "$SCRIPT" decisions "$W" --write --decisions D1,D3 --release v0.1.0 --date 2026-06-06)
check "a second decisions run is a no-op" "printf '%s' \"\$OUT\" | grep -q 'decisions_condensed=0 .*reordered=no' && cmp -s \"\$W\" \"\$T/after2.md\""
OUT=$(python3 "$SCRIPT" decisions "$W" --decisions D1-D3 --release v0.1.0)
check "a range names D2 as well: dry run reports one more to condense" "printf '%s' \"\$OUT\" | grep -q 'decisions_condensed=1'"
OUT=$(python3 "$SCRIPT" decisions "$W" --write --decisions D4 --release v0.1.0 --date 2026-06-06)
check "a Decision already one paragraph long (D4) is byte-identical after: condensed=0, NO CHANGE, no release line added" \
  "printf '%s' \"\$OUT\" | grep -q 'decisions_condensed=0 ' && printf '%s' \"\$OUT\" | grep -q 'NO CHANGE' && cmp -s \"\$W\" \"\$T/after2.md\" && ! grep -A2 '^### D4 ' \"\$W\" | grep -q 'Shipped in'"
check "and the report names it: SKIPPED D4, one paragraph, counted in skipped" \
  "printf '%s' \"\$OUT\" | grep -qx 'SKIPPED D4: one paragraph, already at the condensed form; left whole' && printf '%s' \"\$OUT\" | grep -q 'skipped=1 '"
OUT=$(python3 "$SCRIPT" decisions "$W" --decisions D1,D3 --release v0.1.0 --date 2026-06-06)
check "a Decision already condensed is named too: SKIPPED D1 and D3, already condensed" \
  "printf '%s' \"\$OUT\" | grep -qx 'SKIPPED D1: already condensed (its marker); left whole' && printf '%s' \"\$OUT\" | grep -qx 'SKIPPED D3: already condensed (its marker); left whole'"
OUT=$(python3 "$SCRIPT" decisions "$W" --write --decisions D2 --release "$SHA" --date 2026-06-06)
check "a commit as --release: D2 condenses and its line reads Landed at <sha>, not Shipped in" \
  "printf '%s' \"\$OUT\" | grep -q 'decisions_condensed=1 ' && grep -A2 '^### D2 ' \"\$W\" | grep -q \"Landed at $SHA. Condensed 2026-06-06 at extract\" && ! grep -A2 '^### D2 ' \"\$W\" | grep -q 'Shipped in'"
cp "$W" "$T/after3.md"
# A newest-first section with a straggler, and a run that condenses
# nothing: the order is left alone. One that condenses keeps the
# section newest-first rather than flipping it.
NF="$T/newest.md"
printf -- '---\nname: nf\ntype: maintain\nstatus: active\n---\n## Backlog\n### X (XX)\n- [ ] #XX-1: open\n\n## Decisions\n### D5 (2026-01-05): Five\nOne paragraph.\n\n### D3 (2026-01-03): Three\nOne paragraph.\n\n### D4 (2026-01-04): Four\nOne paragraph.\n\nA second paragraph.\n\n### D1 (2026-01-01): One\nOne paragraph.\n' > "$NF"
cp "$NF" "$T/newest-original.md"
OUT=$(python3 "$SCRIPT" decisions "$NF" --write --decisions D5,D3 --release v0.1.0 --date 2026-06-06)
check "a run that condenses nothing reorders nothing: NO CHANGE, byte-identical, both named as SKIPPED" \
  "printf '%s' \"\$OUT\" | grep -q 'decisions_condensed=0 .*reordered=no' && printf '%s' \"\$OUT\" | grep -q 'NO CHANGE' && cmp -s \"\$NF\" \"\$T/newest-original.md\" && [ \"\$(printf '%s\\n' \"\$OUT\" | grep -c '^SKIPPED D[35]: one paragraph')\" = 2 ]"
OUT=$(python3 "$SCRIPT" decisions "$NF" --write --decisions D4 --release v0.1.0 --date 2026-06-06)
check "a run that condenses in a newest-first section keeps it newest-first: D5 D4 D3 D1" \
  "printf '%s' \"\$OUT\" | grep -q 'decisions_condensed=1 .*reordered=yes order=newest-first' && [ \"\$(grep -E '^### D[0-9]+' \"\$NF\" | cut -d' ' -f2 | tr '\\n' ' ')\" = 'D5 D4 D3 D1 ' ]"
rc=0; python3 "$SCRIPT" decisions "$W" --write --decisions D1 --release v9.9.9 --date 2026-06-06 >"$T/o.txt" 2>"$T/e.txt" || rc=$?
check "a --release that is neither a tag nor a commit: exit 1, stderr names it, file unchanged" \
  "[ \"\$rc\" -eq 1 ] && grep -q 'v9.9.9' \"\$T/e.txt\" && cmp -s \"\$W\" \"\$T/after3.md\""

echo "== Failure exits"
rc=0; python3 "$SCRIPT" decisions "$W" --decisions D9 --release v0.1.0 >"$T/o.txt" 2>"$T/e.txt" || rc=$?
check "a Decision that does not exist is that entry's skip, never the run's refusal: exit 0, the report names D9, file unchanged" \
  "[ \"\$rc\" -eq 0 ] && grep -q '^SKIPPED D9: no Decision heading with this number' \"\$T/o.txt\" && cmp -s \"\$W\" \"\$T/after3.md\""
rc=0; python3 "$SCRIPT" decisions "$W" --decisions D1 >/dev/null 2>&1 || rc=$?
check "decisions without --release: exit 2" '[ "$rc" -eq 2 ]'
rc=0; python3 "$SCRIPT" records "$T/absent.md" >/dev/null 2>&1 || rc=$?
check "a missing file: exit 2" '[ "$rc" -eq 2 ]'
rc=0; python3 "$SCRIPT" records "$W" --bogus >/dev/null 2>&1 || rc=$?
check "an unknown option: exit 2" '[ "$rc" -eq 2 ]'
rc=0; HELP=$(python3 "$SCRIPT" --help 2>/dev/null) || rc=$?
check "--help prints the usage text to stdout and exits 0" '[ "$rc" -eq 0 ] && printf "%s" "$HELP" | grep -q "^Usage:"'
rc=0; python3 "$SCRIPT" "$W" >/dev/null 2>&1 || rc=$?
check "no sub-command: exit 2" '[ "$rc" -eq 2 ]'
printf -- '## Learnings\n- L1: x\n' > "$T/nobacklog.md"
rc=0; python3 "$SCRIPT" records "$T/nobacklog.md" >/dev/null 2>&1 || rc=$?
check "a file with no ## Backlog: records refuses with exit 1" '[ "$rc" -eq 1 ]'

echo "== records: a record closed by a word other than DONE keeps that word"
# A note opening with DECLINED was written back as DONE, dated from
# another sentence: a record closed unbuilt read as built. Each closing
# word completion notes are found to open with is kept with its own date.
CW="$T/closing.md"
{
  printf -- '---\nname: cw\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Evaluate (QE)\n'
  for w in DECLINED DROPPED FORWARDED ROUTED; do
    printf -- '- [x] #QE-%s: Evaluate the %s option. %s %s\n' "$w" "$w" "$LONG" "$LONG"
    printf -- '  %s 2026-03-01 by D3 (the third decision): not built, for its own reasons, %s. A later sentence was measured 2026-03-09.\n' "$w" "$LONG"
  done
  printf -- '\n## Decisions\n### D3 (2026-03-01): The sitting\nOne paragraph.\n'
} > "$CW"
sed -i.bak 's/#QE-DECLINED/#QE-1/; s/#QE-DROPPED/#QE-2/; s/#QE-FORWARDED/#QE-3/; s/#QE-ROUTED/#QE-4/' "$CW" && rm -f "$CW.bak"
OUT=$(python3 "$SCRIPT" records "$CW" --write --date 2026-05-05)
check "all four closing records condense" "printf '%s' \"\$OUT\" | grep -q '^condensed=4 '"
for w in DECLINED DROPPED FORWARDED ROUTED; do
  check "a $w note keeps $w with its own sentence's date, never DONE or the later date" \
    "grep -A1 -- '- \\[x\\] #QE-[0-9]: Evaluate the $w option' \"\$CW\" | grep -q '$w 2026-03-01' && ! grep -A1 -- '- \\[x\\] #QE-[0-9]: Evaluate the $w option' \"\$CW\" | grep -qE 'DONE|2026-03-09;'"
done
# Read anywhere in upper case, the four also matched prose and displaced
# a dated status: a record whose note said `every row would have read
# DROPPED` condensed to `DROPPED n.d.` where it had been `DONE <date>`.
PR="$T/prose.md"
{
  printf -- '---\nname: pr\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Evaluate (QE)\n'
  printf -- '- [x] #QE-1: Probe the build. %s.\n' "$LONG"
  printf -- '  2026-03-01 at commit 0ab12cd: the probe ran, %s. Stale objects meant every row would have read DROPPED, the wrong verdict.\n' "$LONG"
} > "$PR"
OUT=$(python3 "$SCRIPT" records "$PR" --date 2026-05-05)
check "an upper-case closing word in prose is not the record's status: DONE with the note's date, never DROPPED n.d." \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-1 .*: DONE 2026-03-01' && ! printf '%s' \"\$OUT\" | grep -q 'DROPPED n.d.'"
FW="$T/forwarded.md"
{
  printf -- '---\nname: fw\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Evaluate (QE)\n'
  printf -- '- [x] #QE-1: Evaluate the option. %s %s\n' "$LONG" "$LONG"
  printf -- '  FORWARDED 2026-03-01 by D3 (the third decision) as evidence to #QN-2 in explore/next (the sweep); declined here.\n'
  printf -- '\n## Decisions\n### D3 (2026-03-01): The sitting\nOne paragraph.\n'
} > "$FW"
OUT=$(python3 "$SCRIPT" records "$FW" --write --date 2026-05-05)
check "a FORWARDED note keeps where the record went, as a SUPERSEDED one does" \
  "grep -A1 -- '- \\[x\\] #QE-1' \"\$FW\" | grep -qF 'FORWARDED 2026-03-01 by D3 (the third decision) as evidence to #QN-2 in explore/next (the sweep)'"
# The older words were read anywhere in upper case too, so a DONE note
# took its status from prose in its own dated sentence: `carry their
# destination as SUPERSEDED and MOVED do` condensed it to MOVED, and a
# list of the words, `DECLINED, DROPPED, FORWARDED and ROUTED, the
# four`, to DROPPED. A word opening an ID's gloss (`#QE-9 (moved to
# ...)`) describes that ID. A shouted run that opens a clause and ends in
# a date, and a bold `**DONE**:`, are still statuses (the controls); a
# record with no status word is dated by its own `(<date>)` before a
# date its note mentions; and a wrapped line that begins with a status
# word mid-sentence is not where the note starts.
SW="$T/status-words.md"
{
  printf -- '---\nname: sw\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Evaluate (QE)\n'
  printf -- '- [x] #QE-1: Probe the words. %s\n' "$LONG"
  printf -- '  DONE 2026-03-01 at commit 0ab12cd: the new words carry their destination as SUPERSEDED and MOVED do, %s.\n' "$LONG"
  printf -- '- [x] #QE-2: Probe the list. %s\n' "$LONG"
  printf -- '  DONE 2026-03-01 at commit 0ab12cd: DECLINED, DROPPED, FORWARDED and ROUTED, the four closing words, now open a clause, %s.\n' "$LONG"
  printf -- '- [x] #QE-3: Probe the gloss. %s\n' "$LONG"
  printf -- '  DONE 2026-03-01 at commit 0ab12cd: %s; its other half is #QE-9 (moved to explore/next as #QN-6).\n' "$LONG"
  printf -- '- [x] #QE-4: Probe the shouted run. %s\n' "$LONG"
  printf -- '  DECIDED IN PART 2026-03-01 by the user. %s. FULLY DECIDED AND SPENT 2026-03-09 by the user.\n' "$LONG"
  printf -- '- [x] #QE-5: Probe the bold opener. %s\n' "$LONG"
  printf -- '  **DONE**: %s, finished 2026-03-04 at commit 0ab12cd; %s; the box was last used 2026-02-02.\n' "$LONG" "$LONG"
  printf -- '- [x] #QE-6 (2026-03-07): Probe the separator. Compared against a 2026-01-15 snapshot, %s %s %s.\n' "$LONG" "$LONG" "$LONG"
  printf -- '- [x] #QE-7: Probe the wrap. %s\n' "$LONG"
  printf -- '  Learnings: all nineteen carry a disposition (eighteen marked APPLIED or\n'
  printf -- '  MOVED, one marked RESOLVED). %s.\n' "$LONG"
} > "$SW"
OUT=$(python3 "$SCRIPT" records "$SW" --date 2026-05-05)
for n in 1 2 3; do
  check "#QE-$n: a status word in a DONE note's prose, list or gloss is not its status: DONE 2026-03-01" \
    "printf '%s' \"\$OUT\" | grep -q '^#QE-$n .*: DONE 2026-03-01;'"
done
check "a shouted run opening a clause and ending in a date stays the status: DECIDED 2026-03-09 (control)" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-4 .*: DECIDED 2026-03-09'"
check "a bold **DONE**: opener stays the status, dated in its own sentence (control)" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-5 .*: DONE 2026-03-04'"
check "a record with no status word takes its own (date), not a date its note mentions" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-6 .* DONE 2026-03-07;'"
check "a wrapped line beginning MOVED mid-sentence is not the note's start: skipped, never MOVED n.d." \
  "printf '%s' \"\$OUT\" | grep -q '^SKIPPED #QE-7' && ! printf '%s' \"\$OUT\" | grep -q 'MOVED n.d.'"
DS="$T/done-dash.md"
{
  printf -- '---\nname: ds\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Evaluate (QE)\n'
  printf -- '- [x] #QE-1 (2026-03-07): Disposition every Learning; deploy what is durable out of .state/\n'
  printf -- '  Done -- every Learning carries a dated disposition whose\n'
  printf -- '  target exists, %s %s.\n' "$LONG" "$LONG"
} > "$DS"
OUT=$(python3 "$SCRIPT" records "$DS" --date 2026-05-05)
check "an undated note opener right after the one-line task line still starts the note (control)" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-1 .*: DONE 2026-03-07'"
# A code span quotes text -- what a run printed, a file name -- and a
# status word or date inside one is not the record's: a DONE note
# quoting two builds' output, `DONE ...` then `MOVED ...`, condensed to
# the last quote's MOVED and date, and a note with no status word was
# dated by a quoted file name over its own date. The text around a span
# still reads as written: a gloss after a backticked ID still describes
# that ID, and a backticked commit is still the note's (the controls).
CS="$T/code-spans.md"
{
  printf -- '---\nname: cs\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Evaluate (QE)\n'
  printf -- '- [x] #QE-1: Probe the quoted output. %s\n' "$LONG"
  printf -- '  DONE 2026-03-01 at commit 0ab12cd. The probe ran, %s; the old build condenses the note to `DONE 2026-02-02`, the new one to `MOVED 2026-02-01`.\n' "$LONG"
  printf -- '- [x] #QE-2: Probe the quoted file name. %s\n' "$LONG"
  printf -- '  POSTED 2026-03-02 at commit 0ab12cd, drafted as `notes/2026-03-01-post.md`. The probe ran, %s.\n' "$LONG"
  printf -- '- [x] #QE-3: Probe the backticked gloss. %s\n' "$LONG"
  printf -- '  DONE 2026-03-01 at commit 0ab12cd. The probe ran, %s; its other half is `#QE-9` (moved to `explore/next` as `#QN-6`).\n' "$LONG"
  printf -- '- [x] #QE-4: Probe the backticked commit. %s\n' "$LONG"
  printf -- '  DONE 2026-03-01, commit `%s`. The probe ran, %s %s.\n' "$SHA" "$LONG" "$LONG"
} > "$CS"
OUT=$(python3 "$SCRIPT" records "$CS" --date 2026-05-05)
check "a status word quoted in a code span is not the record's status: DONE 2026-03-01, never the quoted MOVED or its date" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-1 .*: DONE 2026-03-01;' && ! printf '%s' \"\$OUT\" | grep -q '^#QE-1 .*MOVED'"
check "a date in a quoted file name never dates the record: DONE 2026-03-02, the note's own date" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-2 .*: DONE 2026-03-02;'"
check "a gloss after a backticked ID still describes that ID: DONE 2026-03-01, never MOVED (control)" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-3 .*: DONE 2026-03-01;' && ! printf '%s' \"\$OUT\" | grep -q '^#QE-3 .*MOVED'"
check "a backticked commit is still listed as the note's commit (control)" \
  "printf '%s' \"\$OUT\" | grep -q \"^#QE-4 .*commits \$SHA\""
# `reasoning in` credited every D<n> the note named, so a suite
# fixture's order, `(D4 D3 D1 D2)`, put a real D3 among a note's
# reasoning and reported the rest as Decisions missing here. A run of
# IDs separated only by spaces, and a code span holding more than the ID
# (a command, a label), name no Decision; a Decision in subject position
# (`D1's rule`) and a span holding the ID alone (`D5`) still cite one.
DR="$T/decision-runs.md"
{
  printf -- '---\nname: dr\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Evaluate (QE)\n'
  printf -- '- [x] #QE-1: Probe the citations. %s\n' "$LONG"
  printf -- '  DONE 2026-03-01 at commit 0ab12cd by D2 (the second decision): %s. The fixture (D4 D3 D9) now runs in order; the command was `--decisions D3,D4`. D1'"'"'s rule still holds, recorded as `D5`.\n' "$LONG"
  printf -- '\n## Decisions\n### D1 (2026-03-01): One\nA.\n### D2 (2026-03-01): Two\nB.\n### D3 (2026-03-01): Three\nC.\n### D4 (2026-03-01): Four\nD.\n### D5 (2026-03-01): Five\nE.\n'
} > "$DR"
OUT=$(python3 "$SCRIPT" records "$DR" --date 2026-05-05)
check "reasoning names the Decisions the note cites (D1, D2, D5), never a space-separated run's or a command's" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-1 .*reasoning in D1, D2, D5;'"
check "an ID in a space-separated run is not reported as a Decision missing here" \
  "! printf '%s' \"\$OUT\" | grep -q 'no such Decision here'"
# A clause kept for an unresolved hash has its status word and date
# trimmed, since the condensed note opens with them, and the separator
# after the date was left behind: `DONE 2026-03-01; , commit ...`, and
# with the opener in bold, `; **, commit ...` or `; .** Commit ...`. A
# clause opening on its own text -- a parenthesis, a path, its own bold
# -- keeps it (the controls). Only $SHA resolves here, so 1a2b3c4 is
# kept in its clause.
SP="$T/separators.md"
{
  printf -- '---\nname: sp\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Evaluate (QE)\n'
  printf -- '- [x] #QE-1: Probe the comma. %s\n  DONE 2026-03-01, commit 1a2b3c4. The probe ran, %s %s.\n' "$LONG" "$LONG" "$LONG"
  printf -- '- [x] #QE-2: Probe the bold comma. %s\n  **DONE 2026-03-02**, commit 1a2b3c4: the probe ran, %s %s.\n' "$LONG" "$LONG" "$LONG"
  printf -- '- [x] #QE-3: Probe the bold stop. %s\n  **DONE 2026-03-03.** Commit 1a2b3c4. The probe ran, %s %s.\n' "$LONG" "$LONG" "$LONG"
  printf -- '- [x] #QE-4: Probe the dash. %s\n  DONE 2026-03-04 \342\200\224 commit 1a2b3c4. The probe ran, %s %s.\n' "$LONG" "$LONG" "$LONG"
  printf -- '- [x] #QE-5: Probe the parenthesis. %s\n  DONE 2026-03-05 (1a2b3c4): the probe ran, %s %s.\n' "$LONG" "$LONG" "$LONG"
  printf -- '- [x] #QE-6: Probe the path. %s\n  DONE 2026-03-06 .claude/x.sh at 1a2b3c4. The probe ran, %s %s.\n' "$LONG" "$LONG" "$LONG"
  printf -- '- [x] #QE-7: Probe the own bold. %s\n  DONE 2026-03-07 **commit 1a2b3c4**. The probe ran, %s %s.\n' "$LONG" "$LONG" "$LONG"
} > "$SP"
OUT=$(python3 "$SCRIPT" records "$SP" --date 2026-05-05)
check "a kept clause drops the comma after the trimmed date: DONE 2026-03-01; commit 1a2b3c4" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-1 .*: DONE 2026-03-01; commit 1a2b3c4\.'"
check "and the bold its trimmed opener closed: DONE 2026-03-02; commit, never ; **," \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-2 .*: DONE 2026-03-02; commit 1a2b3c4\.'"
check "a full stop before the bold close goes too: DONE 2026-03-03; Commit" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-3 .*: DONE 2026-03-03; Commit 1a2b3c4\.'"
check "a dash standing after the date goes: DONE 2026-03-04; commit" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-4 .*: DONE 2026-03-04; commit 1a2b3c4\.'"
check "no condensed line opens a kept clause on a separator" \
  "! printf '%s' \"\$OUT\" | grep -qE '; (\*\*)?([,:)]|\.[ *])'"
check "a clause opening on a parenthesis keeps it (control)" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-5 .*: DONE 2026-03-05; (1a2b3c4)\.'"
check "a clause opening on a path keeps its leading full stop (control)" \
  "printf '%s' \"\$OUT\" | grep -q '^#QE-6 .*: DONE 2026-03-06; \.claude/x\.sh at 1a2b3c4\.'"
check "a clause opening on its own bold keeps it (control)" \
  "printf '%s' \"\$OUT\" | grep -qF '#QE-7' && printf '%s' \"\$OUT\" | grep -qF 'DONE 2026-03-07; **commit 1a2b3c4**.'"

echo "== reflow: one paragraph of wrapped prose"
# An exact-string edit of wrapped prose fails because the author cannot
# guess the breaks, and a hand re-wrap joined a phase's task lines into
# one paragraph and lost four with nothing looking wrong. reflow
# rewraps the one paragraph an edit touched and refuses unless the
# counts hold and a second run changes nothing.
RW="$T/reflow.md"
A30=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
B38=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
cat > "$RW" <<FIX
---
name: rf
type: maintain
status: active
---
## Purpose
A paragraph an edit made ragged: this line was appended to and now runs well past the seventy columns the state files keep,
and this
one is short.

$A30 $B38 - a dash that a naive wrap would put at the head of a line.

## Backlog
### Work (RF)
- [ ] #RF-1: a task line, which stays one line however long it runs past the seventy columns
- [x] #RF-2: a done task

  DONE 2026-01-01 at abc1234: an indented note under the Backlog, which stays one line too.

## Decisions
### D1 (2026-01-01): A call
Same words twice here.

## Learnings
- L1 (2026-01-01): A Learning whose wrap went ragged after an edit added
  words. APPLIED 2026-01-02 to docs/x.md.

  A follow-on paragraph keeps
  its own indent when its entry is reflowed with it, and stays its own paragraph.
- L2 (2026-01-01): Same words twice here.

\`\`\`
a fenced line that is never reflowed
\`\`\`
FIX
cp "$RW" "$T/reflow-original.md"
rc=0; OUT=$(python3 "$SCRIPT" reflow "$RW" --at "was appended to and now runs" 2>&1) || rc=$?
check "reflow --at finds the paragraph across its breaks, dry run prints it and writes nothing" \
  "[ \"\$rc\" -eq 0 ] && printf '%s\n' \"\$OUT\" | grep -q '^reflow: lines 7-9, 3 line(s) -> ' && printf '%s\n' \"\$OUT\" | grep -q '^| A paragraph an edit made ragged' && cmp -s \"\$RW\" \"\$T/reflow-original.md\""
rc=0; python3 "$SCRIPT" reflow "$RW" --at "was appended to and now runs" --write >"$T/rf.txt" 2>&1 || rc=$?
check "the write rewraps that paragraph alone: every line at most 70 columns, the text and every other line unchanged" \
  "[ \"\$rc\" -eq 0 ] && grep -q WRITTEN \"\$T/rf.txt\" && [ \"\$(sed -n '/^A paragraph/,/^\$/p' \"\$RW\" | awk 'length > 70' | wc -l)\" -eq 0 ] && [ \"\$(sed -n '/^A paragraph/,/^\$/p' \"\$RW\" | tr -s ' \n' ' ')\" = \"\$(sed -n '/^A paragraph/,/^\$/p' \"\$T/reflow-original.md\" | tr -s ' \n' ' ')\" ] && [ \"\$(sed '/^A paragraph/,/^\$/d' \"\$RW\")\" = \"\$(sed '/^A paragraph/,/^\$/d' \"\$T/reflow-original.md\")\" ]"
cp "$RW" "$T/reflow-after1.md"
rc=0; python3 "$SCRIPT" reflow "$RW" --at "was appended to and now runs" --write >"$T/rf.txt" 2>&1 || rc=$?
check "a second reflow of the same paragraph: NO CHANGE, byte-identical" \
  "[ \"\$rc\" -eq 0 ] && grep -qx 'NO CHANGE' \"\$T/rf.txt\" && cmp -s \"\$RW\" \"\$T/reflow-after1.md\""
DASH=$(grep -n "^$A30" "$RW" | cut -d: -f1)
rc=0; python3 "$SCRIPT" reflow "$RW" --line "$DASH" --write >"$T/rf.txt" 2>&1 || rc=$?
check "a break that would open a line on '-' moves back a word, so no continuation reads as a list item" \
  "[ \"\$rc\" -eq 0 ] && ! sed -n \"\${DASH},/^\$/p\" \"\$RW\" | tail -n +2 | grep -q '^- ' && sed -n \"\${DASH},/^\$/p\" \"\$RW\" | grep -q '^$B38 - a dash'"
L1=$(grep -n '^- L1 ' "$RW" | cut -d: -f1)
rc=0; python3 "$SCRIPT" reflow "$RW" --line "$L1" --write >"$T/rf.txt" 2>&1 || rc=$?
check "a Learning reflows with a hanging indent and keeps its marker; the Learning count holds" \
  "[ \"\$rc\" -eq 0 ] && grep -qx -- '- L1 (2026-01-01): A Learning whose wrap went ragged after an edit' \"$RW\" && grep -qx '  added words\. APPLIED 2026-01-02 to docs/x\.md\.' \"$RW\" && [ \"\$(grep -c '^- L[0-9]' \"$RW\")\" -eq 2 ] && grep -q 'learnings=2' \"\$T/rf.txt\""
rc=0; python3 "$SCRIPT" reflow "$RW" --line "$((L1 + 3))" --write >"$T/rf.txt" 2>&1 || rc=$?
check "the follow-on paragraph is its own paragraph and keeps its two-space indent" \
  "[ \"\$rc\" -eq 0 ] && grep -qx '  A follow-on paragraph keeps its own indent when its entry is' \"$RW\" && grep -qx '  reflowed with it, and stays its own paragraph\.' \"$RW\" && grep -q '^- L2 ' \"$RW\""
cp "$RW" "$T/reflow-before-refusals.md"
RF1=$(grep -n '^- \[ \] #RF-1' "$RW" | cut -d: -f1)
rc=0; python3 "$SCRIPT" reflow "$RW" --line "$RF1" --write >/dev/null 2>"$T/rf-e.txt" || rc=$?
check "a run holding a checkbox line is refused (exit 1), file unchanged" \
  "[ \"\$rc\" -eq 1 ] && grep -q 'checkbox line' \"\$T/rf-e.txt\" && cmp -s \"\$RW\" \"\$T/reflow-before-refusals.md\""
rc=0; python3 "$SCRIPT" reflow "$RW" --at "an indented note under the Backlog" --write >/dev/null 2>"$T/rf-e.txt" || rc=$?
check "an indented note under ## Backlog is refused (exit 1)" \
  "[ \"\$rc\" -eq 1 ] && grep -q 'indented note under ## Backlog' \"\$T/rf-e.txt\" && cmp -s \"\$RW\" \"\$T/reflow-before-refusals.md\""
rc=0; python3 "$SCRIPT" reflow "$RW" --at "a fenced line" --write >/dev/null 2>"$T/rf-e.txt" || rc=$?
check "a fenced block is refused (exit 1)" "[ \"\$rc\" -eq 1 ] && grep -q 'fenced' \"\$T/rf-e.txt\" && cmp -s \"\$RW\" \"\$T/reflow-before-refusals.md\""
rc=0; python3 "$SCRIPT" reflow "$RW" --at "Same words twice here." >/dev/null 2>"$T/rf-e.txt" || rc=$?
check "--at held by two paragraphs is refused (exit 1), naming both" \
  "[ \"\$rc\" -eq 1 ] && grep -q 'held by 2 paragraph' \"\$T/rf-e.txt\""
# A lone `#` the break lands at a line's head reads as a heading: the
# heading count moves, and the run is refused rather than written.
printf '\n%s %s # 4 is an issue number a wrap would turn into a heading.\n' "$A30" "$B38" >> "$RW"
cp "$RW" "$T/reflow-hash.md"
HASH=$(grep -n "^$A30 $B38 #" "$RW" | cut -d: -f1)
rc=0; python3 "$SCRIPT" reflow "$RW" --line "$HASH" --write >/dev/null 2>"$T/rf-e.txt" || rc=$?
check "a rewrap that would open a line on '# ' changes the heading count: refused (exit 1), file unchanged" \
  "[ \"\$rc\" -eq 1 ] && grep -q 'counts changed' \"\$T/rf-e.txt\" && cmp -s \"\$RW\" \"\$T/reflow-hash.md\""
rc=0; python3 "$SCRIPT" reflow "$RW" >/dev/null 2>&1 || rc=$?
rc2=0; python3 "$SCRIPT" reflow "$RW" --line 7 --at x >/dev/null 2>&1 || rc2=$?
check "reflow with neither --line nor --at, or with both: exit 2" '[ "$rc" -eq 2 ] && [ "$rc2" -eq 2 ]'

echo
if [ "$RESULT" -eq 0 ]; then echo "REWRITE ACCEPTANCE: ALL CHECKS PASS"; else echo "REWRITE ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
