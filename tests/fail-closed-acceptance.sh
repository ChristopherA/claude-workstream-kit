#!/bin/sh
# Offline acceptance test for the fail-closed prose rewrites: `records`,
# `decisions` and `learnings` in workstream-rewrite.py check every
# condensed entry against structural invariants before writing, skip and
# report an entry that breaks one, and never refuse a whole run for one
# entry's sake. Each fixture is the shape of a real finding:
#
#   records: a wrapped description whose next line opens with a date was
#     cut mid-sentence (`... Opened` / `<date> from a question`) and
#     its note re-opened on a later sentence's verb; the run reported only
#     its byte figure. It must come out SKIPPED, beside a control that
#     condenses in the same run.
#   records: a completion note written as one indented list item is
#     condensed as a note; several such items are skipped by name.
#   decisions: a later paragraph that corrects the kept one (OVERTAKEN)
#     was dropped in silence; a Decision that ACTIVE.md cites in any
#     wording was condensed; a Decision holding a sub-heading refused the
#     whole range with `structure changed`.
#   learnings: a passing mention of `integration target` was kept as a
#     target and refused the entry over a sentence the author could not
#     find.
#   the invariant function itself: a description that is not the
#     original's opening, and a condensed note holding words the record
#     does not, are both breaches.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-rewrite.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-fail-closed-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT
check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

PAD="the sentence pads the record past the four hundred byte trigger the condenser fires at, with a few more words besides so no record is passed over for being short"
mkdir -p "$T/.state/workstreams/maintain/fixture"
W="$T/.state/workstreams/maintain/fixture/workstream.md"
{
  printf -- '---\nname: fixture\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Build (QF)\n'
  printf -- '- [x] #QF-1: Reconcile the widget count with the ledger, %s. Opened\n' "$PAD"
  printf -- '  2026-01-11 from a question about the ledger. DONE 2026-01-31: reconciled, %s. MERGED 2026-01-31 in `1cd23ef`; commits 0ab12cd, 1cd23ef.\n' "$PAD"
  printf -- '- [x] #QF-2: Reconcile the gadget count with the ledger, %s.\n' "$PAD"
  printf -- '  DONE 2026-01-31 at 0ab12cd: reconciled, %s.\n' "$PAD"
  printf -- '- [x] #QF-3: Build the sprocket, %s.\n' "$PAD"
  printf -- '  DONE 2026-09-01: built and checked, %s. MERGED 2026-09-04 in 0ab12cd after a review that took three days.\n' "$PAD"
  printf -- '- [x] #QF-4: Build the flange, %s.\n' "$PAD"
  printf -- '  - DONE 2026-09-02 at 0ab12cd: built and checked, %s,\n' "$PAD"
  printf -- '    and the wrapped continuation of the bullet stays with it.\n'
  printf -- '- [x] #QF-5: Build the gasket, %s.\n' "$PAD"
  printf -- '  - DONE 2026-09-03 at 0ab12cd: built, %s.\n' "$PAD"
  printf -- '  - DONE 2026-09-05: checked again after a second report, %s.\n' "$PAD"
  printf -- '- [x] #QF-6: Document the marker form, `Condensed <date> at extract`, %s.\n' "$PAD"
  printf -- '  DONE 2026-09-06 at 0ab12cd: documented, %s.\n' "$PAD"
  printf -- '\n## Decisions\n'
  printf -- '### D4 (2026-09-04): The release ships the sprocket\nThe release ships the sprocket and the flange, commits 0ab12cd to 1cd23ef.\n\nThe second paragraph says why, %s.\n\n' "$PAD"
  printf -- '### D3 (2026-09-03): The release names its range\nThe release names the commit range 0ab12cd to 1cd23ef as public.\n\nOVERTAKEN 2026-02-11: only the first commit of that range is public.\n\n'
  printf -- '### D2 (2026-09-02): The steps the first pass skipped\nThe first pass ran what it could.\n\nThe steps it skipped: the rotation, the archive and the receive, %s.\n\n' "$PAD"
  printf -- '### D1 (2026-09-01): The plan has two parts\nThe plan has two parts, each its own heading below.\n\n#### Part one\nThe first part, %s.\n\n' "$PAD"
  printf -- '## Learnings\n'
  printf -- '- L1 (2026-09-01): The widget count drifts when the ledger is read before the sync, %s. A second sentence explains the mechanism, which was a cache read before the write landed (an integration target named and never acted on). APPLIED 2026-09-02 to docs/widgets.md.\n' "$PAD"
  printf -- '- L2 (2026-09-01): The gadget count drifts too, %s. A second sentence explains it. Integration target: docs/gadgets.md. APPLIED 2026-09-02 to docs/gadgets.md.\n' "$PAD"
} > "$W"
printf -- '---\nworkstream: maintain/fixture\ntask: none\n---\n## Now\nNothing.\n\n## Next\nRun the steps the first pass skipped, which D2 lists.\n\n## Blockers\nNone\n' > "$T/.state/ACTIVE.md"
git -C "$T" init -q
git -C "$T" config user.email fixture@example.invalid
git -C "$T" config user.name Fixture
git -C "$T" config commit.gpgsign false
git -C "$T" config tag.gpgsign false
git -C "$T" add -A && git -C "$T" commit -q -m fixture
git -C "$T" -c tag.forceSignAnnotated=false tag -a v0.1.0 -m release

echo "== records: invariants skip what a split would cut, and the rest of the run proceeds"
rc=0; OUT=$(python3 "$SCRIPT" records "$W" --date 2026-12-04 2>"$T/e.txt") || rc=$?
check "the run exits 0 with no refusal on stderr" "[ \"\$rc\" -eq 0 ] && ! grep -qi 'refus' \"$T/e.txt\""
check "a description cut mid-sentence at a date-led continuation is SKIPPED, the reason naming the cut" \
  "printf '%s\n' \"\$OUT\" | grep -q '^SKIPPED #QF-1: fails a structural check, left whole: the kept description does not end a sentence (\\.\\.\\.[^)]* Opened) and the note opens on no status word'"
check "the same record ended at a full stop condenses in the same run (control)" \
  "printf '%s\n' \"\$OUT\" | grep -q '^#QF-2 ' && ! printf '%s\n' \"\$OUT\" | grep -q '^SKIPPED #QF-2'"
check "a note whose condensed form would open on a later sentence's verb (MERGED over DONE) is SKIPPED" \
  "printf '%s\n' \"\$OUT\" | grep -q '^SKIPPED #QF-3: .*would open on MERGED, a later clause.s word, not on the note.s own lead DONE'"
check "a note written as one indented list item condenses, and stays one bullet" \
  "printf '%s\n' \"\$OUT\" | grep -q '^#QF-4 [0-9]*->[0-9]*: - DONE 2026-09-02'"
check "a note written as several indented list items is SKIPPED by name" \
  "printf '%s\n' \"\$OUT\" | grep -q '^SKIPPED #QF-5: a completion note written as several indented list items'"
check "a record whose description quotes the marker form is condensed, never read as already condensed" \
  "printf '%s\n' \"\$OUT\" | grep -q '^#QF-6 [0-9]*->[0-9]*: DONE 2026-09-06'"
check "the report counts the records it passes over as already condensed (none yet)" \
  "printf '%s\n' \"\$OUT\" | head -1 | grep -q ' already_condensed=0'"
python3 "$SCRIPT" records "$W" --write --date 2026-12-04 >/dev/null
check "the written bullet note reads as one line under the task line, the wrapped continuation folded in" \
  "grep -A1 -- '- \\[x\\] #QF-4:' \"$W\" | tail -1 | grep -q '^  - DONE 2026-09-02; .*Condensed 2026-12-04 at extract' && ! grep -q 'the wrapped continuation of the bullet' \"$W\""
check "the skipped records are byte-identical" \
  "grep -qF '. Opened' \"$W\" && grep -qF 'MERGED 2026-09-04 in 0ab12cd after a review' \"$W\" && grep -qF 'DONE 2026-09-05: checked again' \"$W\""
rc=0; python3 "$SCRIPT" records "$W" --date 2026-12-04 > "$T/again.txt" || rc=$?
check "a second run changes nothing" "[ \"\$rc\" -eq 0 ] && grep -q '^NO CHANGE' \"$T/again.txt\""
check "the second run counts the records it passes over, so none is passed over in silence" "head -1 \"$T/again.txt\" | grep -q ' already_condensed=3'"

echo "== decisions: per-entry skips, never a whole-run refusal"
rc=0; OUT=$(python3 "$SCRIPT" decisions "$W" --decisions D1-D4,D9 --release v0.1.0 --date 2026-12-04 2>"$T/e.txt") || rc=$?
check "a range holding a sub-headed Decision exits 0 with no structure refusal" \
  "[ \"\$rc\" -eq 0 ] && ! grep -q 'structure changed' \"$T/e.txt\""
check "the sub-headed Decision is SKIPPED by name, its sub-heading quoted" \
  "printf '%s\n' \"\$OUT\" | grep -q '^SKIPPED D1: holds sub-headings (#### Part one)'"
check "a Decision whose later paragraph corrects the kept one is SKIPPED, the correction quoted" \
  "printf '%s\n' \"\$OUT\" | grep -q '^SKIPPED D3: a later paragraph corrects or qualifies the one the condensation keeps (OVERTAKEN 2026-02-11'"
check "a Decision ACTIVE.md cites in any wording is held" \
  "printf '%s\n' \"\$OUT\" | grep -q '^SKIPPED D2: cited by live content at .state/ACTIVE.md'"
check "a number with no Decision is that entry's skip" \
  "printf '%s\n' \"\$OUT\" | grep -q '^SKIPPED D9: no Decision heading with this number'"
check "the rest of the range condenses, and the report names the paragraph it drops" \
  "printf '%s\n' \"\$OUT\" | grep -q '^D4 .*\\[drops paragraph: The second paragraph says why'"

echo "== learnings: a passing mention of an integration target is no target"
rc=0; OUT=$(python3 "$SCRIPT" learnings "$W" 2>"$T/e.txt") || rc=$?
check "the Learning that mentions an integration target in passing condenses" \
  "[ \"\$rc\" -eq 0 ] && printf '%s\n' \"\$OUT\" | grep -q '^L1 ' && ! printf '%s\n' \"\$OUT\" | grep -q '^SKIPPED L1'"
python3 "$SCRIPT" learnings "$W" --write >/dev/null
check "its passing-mention sentence is dropped and its disposition kept" \
  "! grep -q 'never acted on' \"$W\" && grep -A5 -- '^- L1 ' \"$W\" | tr '\\n' ' ' | tr -s ' ' | grep -q 'APPLIED 2026-09-02 to docs/widgets.md'"
check "the rule's form, Integration target: <where>, is still kept (control)" \
  "grep -A3 -- '^- L2 ' \"$W\" | tr '\\n' ' ' | grep -q 'Integration target: docs/gadgets.md'"

echo "== the invariant function"
INV=$(cd "$KIT_DIR/.claude/scripts" && python3 -c '
import importlib.util
spec = importlib.util.spec_from_file_location("wr", "workstream-rewrite.py")
wr = importlib.util.module_from_spec(spec); spec.loader.exec_module(wr)
print("prefix", wr.invariant_breach("Build the widget. It is round.", "Build the gadget.", "DONE 2026-01-02.", "DONE 2026-01-02. Condensed 2026-12-04 at extract; full record in git before that commit."))
print("novel", wr.invariant_breach("Build the widget.", "Build the widget.", "DONE 2026-01-02 at abc1234: built.", "DONE 2026-01-02; commits abc1234; shipped to every consumer. Condensed 2026-12-04 at extract; full record in git before that commit."))
print("clean", wr.invariant_breach("Build the widget.", "Build the widget.", "DONE 2026-01-02 at abc1234: built.", "DONE 2026-01-02; commits abc1234. Condensed 2026-12-04 at extract; full record in git before that commit."))
' 2>/dev/null)
check "a kept description that is not the original's opening is a breach" "printf '%s\n' \"\$INV\" | grep -q \"^prefix the kept description is not the original's opening\""
check "a condensed note holding words the record does not is a breach" "printf '%s\n' \"\$INV\" | grep -q '^novel the condensed note holds words the record does not (shipped to every consumer)'"
check "a faithful condensation is no breach (control)" "printf '%s\n' \"\$INV\" | grep -qx 'clean None'"

echo
if [ "$RESULT" -eq 0 ]; then echo "FAIL-CLOSED ACCEPTANCE: ALL CHECKS PASS"; else echo "FAIL-CLOSED ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
