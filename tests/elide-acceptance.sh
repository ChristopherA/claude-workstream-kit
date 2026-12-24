#!/bin/sh
# Offline acceptance test for `workstream-rewrite.py elide`: a completed
# record's note leaves for a pointer naming the commit, path and lines
# that hold it. The contract is that the tool cannot misstate a record,
# so each case the summarizer before it got wrong is a fixture here: a
# status or date taken from elsewhere in the note, a Decision citation
# without its home, a correction dropped, a description cut, a commit
# mislisted, an emphasis span divided. Then the refusals, the holds, the
# preconditions, the pointer resolving after a rename, a second run, and
# the check before writing fired at planted faults.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-rewrite.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-elide-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

cd "$T"
git init -q -b main
git config user.email fixture@example.invalid
git config user.name Fixture
git config commit.gpgsign false
D=.state/workstreams/maintain/fleet
W=$D/workstream.md
O=.state/workstreams/feature/other/workstream.md
mkdir -p "$D" .state/workstreams/feature/other

# Lines that make a note long enough to leave, with no date or status.
fill() {
  for _ in 1 2 3 4 5; do
    printf '  the run read every fixture twice and the second reading agreed with the first,\n'
  done
  printf '  and nothing else moved.\n'
}

{
cat <<'FX'
---
name: fleet
type: maintain
status: active
created: 2026-01-01
---
## Purpose
Keep the fleet running.

## Backlog

### Builds (QA)
- [x] #QA-1: Build the reader.
  It reads the whole page.
  2026-01-05: the provenance, an earlier session.
  DONE 2026-02-09 at 1234567abc: built, reasoning in D4 there.
FX
fill
cat <<'FX'
- [x] #QA-2: Port the writer to the new form, keeping
  every flag the old one took, since the next sitting after
  2026-03-14 is 2026-04-12.
  BUILT 2026-03-20, UNPUSHED.
FX
fill
cat <<'FX'

  PUSHED 2026-03-22 after the gate.
- [x] #QA-3: Drop the shim.
  DROPPED 2026-03-01: the shim stayed.
FX
fill
cat <<'FX'
- [x] #QA-4: Measure the reader.
  DONE 2026-03-02: the reading above did not
  hold, since the reader was never slow.
FX
fill
cat <<'FX'
- [x] #QA-5: Write the **long form
  of the heading** in the page.
  DONE 2026-03-03: sha1 da39a3ee5e6b4b0d3255bfef95601890afd80709, see
  https://example.invalid/x#abc1234 for the page.
FX
fill
cat <<'FX'
- [x] #QA-6: Mend the span.
  DONE 2026-03-04: the **note opens a span and never closes it.
FX
fill
cat <<'FX'
- [x] #QA-7: MOVED 2026-03-05 to feature/other as #QB-1. Original text follows. Read the whole of the log and say what each line is for. DONE 2026-03-06.
- [x] #QA-8: Carry the open child.
  DONE 2026-03-07: carried.
FX
fill
cat <<'FX'
  - [ ] #QA-8a: The child under it.
- [x] #QA-9: Carry the spaced child.
  DONE 2026-03-08: carried.
FX
fill
cat <<'FX'

  - [ ] #QA-9a: The child after a blank.
- [x] #QA-10: Keep the lazy line.
  DONE 2026-03-09: kept.
FX
fill
cat <<'FX'
a lazy flush-left continuation of the note.

- [x] #QA-11: Print the order before the cutoff, which falls
  2026-03-14 for the print run and is fixed by the shop, so that nothing
FX
fill
cat <<'FX'
- [x] #QA-12: Rename the tool.
  DONE 2026-03-10: short.
- [x] #QA-13: Log the readings.
  DONE 2026-03-11: logged.
FX
fill
cat <<'FX'
- [x] #QA-14: Log the second readings.
  DONE 2026-03-12: logged, see #QA-15 completion note for the method.
FX
fill
cat <<'FX'
- [x] #QA-15: Write the method.
  DONE 2026-03-13: written.
FX
fill
cat <<'FX'
- [x] #QA-16: Tidy the notes.
  DONE 2026-03-13 at 1234567. Condensed 2026-03-14 at extract; full record in git before that commit.
FX
fill
cat <<'FX'
- [x] #QA-17: Keep this one whole.
  DONE 2026-03-15: kept by name.
FX
fill
cat <<'FX'
- [x] #QA-18: List the findings:
  - DONE 2026-03-16: listed as bullets.
FX
fill
cat <<'FX'
- [x] #QA-19: Describe the plan in full with no note under it, only
  a description that wraps and wraps again without a status or a date,
FX
fill
cat <<'FX'
- [x] #QA-21: Count the parts.
  DONE 2026-03-17: counted.
FX
fill
cat <<'FX'
- [x] #QA-22: Mend the code span.
  DONE 2026-03-18: the `note opens a code span and never closes it.
FX
fill
cat <<'FX'
- [x] #QA-23: Take the count from the
  DONE 2026-03-19: taken.
FX
fill
cat <<'FX'
- [x] #QA-24: List the parts marked
  DONE or left open, and say which.
FX
fill
cat <<'FX'
- [x] #QA-26: Check the four rules.
  DONE 2026-03-21: checked, and the
  task's rule list was widened to all nine.
FX
fill
cat <<'FX'
- [x] #QA-27: Name the menu item.
  DONE 2026-03-22: it is not the name this task line gives.
FX
fill
cat <<'FX'
- [x] #QA-29: Send what it finds.
  DONE 2026-03-24: nothing was sent, whatever the task line says.
FX
fill
cat <<'FX'
- [x] #QA-28: Run the long task.
  DONE 2026-03-23: the task ran, and the task list is empty.
FX
fill
cat <<'FX'
- [ ] #QA-20: Use the readings in the #QA-13 record.

## Archive

### Old builds (QC)
- [x] #QC-1: Archive the old reader.
  DONE 2026-01-20: archived.
FX
fill
cat <<'FX'

## Decisions
### D4 (2026-01-02): A different Decision of this workstream
Because.

## Deletion Criteria
- [ ] Never.
FX
} > "$W"
cat > "$O" <<'FX'
---
name: other
type: feature
status: active
created: 2026-01-01
---
## Backlog
### Work (QB)
- [ ] #QB-1: Read the log.
- [ ] #QB-2: Order from the count of #QA-21 in maintain/fleet (the parts), and not #QA-18 in feature/else.
- [ ] #QB-3: Follow the order #QA-2 (the port) set.
- [ ] #QC-1: Write a reader of our own.
- [x] #QB-4: Read the span #QA-5 (the heading) named.
FX
cat > .state/ACTIVE.md <<'FX'
---
workstream: feature/other
task: "#QC-1 - the reader"
---
## Now
#QC-1 (the reader) waits on what #QA-9 (the spaced child) carried.
FX
save() { git add -A; git commit -qm "$1"; }
save one
cp "$W" "$T/.git/before.md"
B="$T/.git/before.md"; A="$T/.git/after.md"; S="$T/.git"
HEAD12=$(git rev-parse --short=12 HEAD)

run() { python3 "$SCRIPT" elide "$W" --date 2026-05-01 --keep '#QA-17' "$@" 2>"$S/err"; }
rc=0; run > "$S/dry" || rc=$?
check "a dry run exits 0 and writes nothing" '[ $rc -eq 0 ] && cmp -s "$W" "$B" && ! grep -q "^WRITTEN" "$S/dry"'
rc=0; run --write > "$S/wrote" || rc=$?
cp "$W" "$A"
check "a write exits 0 and says so" '[ $rc -eq 0 ] && grep -q "^WRITTEN" "$S/wrote"'
check "the dry run reported what the write did" 'grep -v "^WRITTEN" "$S/wrote" | cmp -s - "$S/dry"'

# One record's own lines, by ID, from a file.
rec() { awk -v id="$1:" '/^- \[|^#/{on=($3==id)} on' "$2"; }
elided() { rec "$1" "$A" | grep -q '^  Note elided 2026-05-01; full text at '; }
whole() { rec "$1" "$B" > "$S/a"; rec "$1" "$A" > "$S/b"; [ -s "$S/a" ] && cmp -s "$S/a" "$S/b"; }
said() { grep -q "$1" "$S/dry"; }

# --- the must-not cases ---
check "a status and dates: the note leaves and none of them is written" \
  'elided "#QA-1" && ! rec "#QA-1" "$A" | grep -q "2026-01-05\|2026-02-09\|DONE"'
check "a line under the task that opens on no status is description and stays" \
  'rec "#QA-1" "$A" | sed -n 2p | grep -q "^  It reads the whole page\.$"'
check "a note opening on a status other than done is held whole" \
  'whole "#QA-3" && said "^HELD #QA-3: its note qualifies its own task line (DROPPED)"'
check "a Decision citation: none is written" 'elided "#QA-1" && ! rec "#QA-1" "$A" | grep -q "D4"'
check "a later correction leaves with the clause it corrects, both paragraphs" \
  'elided "#QA-2" && ! rec "#QA-2" "$A" | grep -q "PUSHED"'
check "a correction of the task line, wrapped across lines, holds the record" \
  'whole "#QA-4" && said "^HELD #QA-4: its note qualifies its own task line (did not hold)"'
check "a note naming its own task line holds the record, wrapped or not" \
  'whole "#QA-26" && said "^HELD #QA-26: its note qualifies its own task line (the task.s)" && whole "#QA-27" && said "^HELD #QA-27: .*(this task line)" && whole "#QA-29" && said "^HELD #QA-29: .*(the task line)"'
check "a note that only says the word task leaves" 'elided "#QA-28"'
check "a description wrapping onto lowercase and a mid-sentence date is byte-identical" \
  'rec "#QA-2" "$B" | head -3 > "$S/a"; rec "#QA-2" "$A" | head -3 | cmp -s - "$S/a" && [ "$(rec "#QA-2" "$A" | wc -l)" -eq 4 ]'
check "a one-line MOVED record is left whole and listed" \
  'whole "#QA-7" && said "^LEFT (no note under the task line): .*#QA-7"'
check "a checksum and a URL fragment: the only commit written is HEAD" \
  'elided "#QA-5" && ! rec "#QA-5" "$A" | grep -q "da39a3ee\|abc1234" && rec "#QA-5" "$A" | grep -q "at ${HEAD12}:"'
check "emphasis open across a wrapped task line keeps both ends" \
  'elided "#QA-5" && rec "#QA-5" "$A" | head -2 | tr -d "\n" | grep -q "[*][*]long form  of the heading[*][*]"'
check "a note holding an unpaired emphasis mark is refused" \
  'whole "#QA-6" && said "^SKIPPED #QA-6: the cut would divide"'

check "... and one holding an unpaired backtick" 'whole "#QA-22" && said "^SKIPPED #QA-22: the cut would divide"'

# --- refusals and what is left ---
check "a cut that would leave the description on a dangling word is refused" \
  'whole "#QA-23" && said "^SKIPPED #QA-23: the description would end mid-sentence"'
check "an undated status word under a task line ending open is not a note" \
  'whole "#QA-24" && said "^SKIPPED #QA-24: the task line ends open and an undated line"'
check "an open checkbox directly under the note leaves the record whole" \
  'whole "#QA-8" && said "^SKIPPED #QA-8: an indented checkbox line" && grep -q "^  - \[ \] #QA-8a: The child under it\.$" "$A"'
check "an open checkbox after a blank line stays in place under the pointer" \
  'rec "#QA-9" "$A" | sed -n 2p | grep -q "^  Note elided" && rec "#QA-9" "$A" | sed -n 4p | grep -q "^  - \[ \] #QA-9a: The child after a blank\.$"'
check "a lazy flush-left line after the note refuses the record" \
  'whole "#QA-10" && said "^SKIPPED #QA-10: a flush-left line"'
check "a date-led wrap under a task line ending open is not a note" \
  'whole "#QA-11" && said "^SKIPPED #QA-11: the task line ends open and the date"'
check "a short note stays and is listed" 'whole "#QA-12" && said "^LEFT (note of 400 bytes or less): .*#QA-12"'
check "a note an earlier condenser wrote is held" 'whole "#QA-16" && said "^HELD #QA-16: an earlier condenser"'
check "--keep leaves a record whole" 'whole "#QA-17" && said "^KEPT #QA-17"'
check "a note of bullets leaves" 'elided "#QA-18"'
check "a long description with no opener is refused" \
  'whole "#QA-19" && said "^SKIPPED #QA-19: no line under the task line opens a note"'
check "an archived record elides too" 'elided "#QC-1"'

# --- the live-content hold ---
check "a record live content cites is held, whatever the wording" \
  'whole "#QA-13" && said "^HELD #QA-13: cited by live content at"'
check "a record another workstream's open task cites is held; one homed elsewhere is not" \
  'whole "#QA-21" && said "^HELD #QA-21: cited by live content at .*feature/other" && elided "#QA-18"'
check "a home-less citation of an elided record in another file's live content is listed, at its line" \
  'elided "#QA-2" && said "^HOMELESS #QA-2: cited at $O:11 with no home, so it held nothing: .*Follow the order"'
check "... and one in ACTIVE.md, which points at another workstream" \
  'elided "#QA-9" && said "^HOMELESS #QA-9: cited at .state/ACTIVE.md:6 with no home"'
check "an ID the citing file defines is its own, in ACTIVE.md the pointed-at file's, and is not listed" \
  'elided "#QC-1" && ! said "^HOMELESS #QC-1"'
check "a citation in closed content is not listed, and the count is the lines" \
  '! said "^HOMELESS #QA-5" && said " homeless=2$" && [ "$(grep -c "^HOMELESS" "$S/dry")" -eq 2 ]'
check "a record cited only by a note this run elides is released" \
  'elided "#QA-14" && elided "#QA-15" && said "^RELEASED #QA-15"'

# --- structure and the pointer ---
boxes() { grep -oE '^ *- \[[ x]\] #[A-Z0-9a-z-]+' "$1"; }
check "every heading and checkbox is unchanged" \
  'boxes "$B" > "$S/a"; boxes "$A" | cmp -s - "$S/a" && grep "^#" "$B" > "$S/a" && grep "^#" "$A" | cmp -s - "$S/a"'
check "the only lines added are pointers of the one form" \
  '[ "$(diff "$B" "$A" | grep "^> " | grep -vc "^>   Note elided 2026-05-01; full text at ${HEAD12}:$W lines [0-9]*-[0-9]*\.$")" -eq 0 ]'
expand() { # each pointer replaced by what `git show` holds at its range
  while IFS= read -r l; do
    case $l in
      '  Note elided '*) at=${l#*full text at }; ref=${at%% lines *}; r=${at##* lines }; r=${r%.}
        git show "$ref" | sed -n "${r%-*},${r#*-}p" ;;
      *) printf '%s\n' "$l" ;;
    esac
  done < "$1"
}
check "git show at every pointer rebuilds the original byte for byte" 'expand "$A" | cmp -s - "$B"'
save two
git mv "$D" .state/workstreams/maintain/renamed; save renamed
check "... and still does after the workstream is renamed" \
  'expand .state/workstreams/maintain/renamed/workstream.md | cmp -s - "$B"'
git mv .state/workstreams/maintain/renamed "$D"; save back
rc=0; run --write > "$S/again" || rc=$?
check "a second run is a no-op that lists the pointers as already elided" \
  '[ $rc -eq 0 ] && grep -q "^NO CHANGE" "$S/again" && grep -q "^LEFT (already elided): #QA-1," "$S/again" && cmp -s "$W" "$A"'
awk '{print} /^- \[x\] #QC-1:/{getline; print; print "  2026-05-02: a later addendum."; for(i=0;i<6;i++) print "  the run read every fixture twice and the second reading agreed with the first,"; print "  and that is all."}' "$W" > "$S/w"
cp "$S/w" "$W"; save addendum
run --write > "$S/add" || :
check "a note added under a pointer leaves for a second pointer, the first kept" \
  '[ "$(rec "#QC-1" "$W" | grep -c "^  Note elided")" = 2 ] && ! grep -q "a later addendum" "$W"'
save three

# --- preconditions: each refuses the run and writes nothing ---
refused() { rc=0; python3 "$SCRIPT" elide "$1" --write >"$S/out" 2>"$S/err" || rc=$?; [ $rc -eq 1 ] && grep -q "$2" "$S/err"; }
cp "$B" "$W"; save restored
printf '\n' >> "$W"; cp "$W" "$S/dirty"
check "a file that differs from HEAD is refused" 'refused "$W" "differs from HEAD" && cmp -s "$W" "$S/dirty"'
git add "$W"
check "... staged or not" 'refused "$W" "differs from HEAD" && cmp -s "$W" "$S/dirty"'
git checkout -q HEAD -- "$W"
F=.state/workstreams/fix/new/workstream.md
mkdir -p .state/workstreams/fix/new; cp "$B" "$F"
check "an untracked file is refused" 'refused "$F" "not tracked" && cmp -s "$F" "$B"'
N=$(mktemp -d "${TMPDIR:-/tmp}/ws-elide-none.XXXXXX"); cp "$B" "$N/workstream.md"
check "a file outside a repository is refused" 'refused "$N/workstream.md" "not in a git repository"'
rm -rf "$N"
awk '{printf "%s\r\n", $0}' "$B" > "$F"; cp "$F" "$S/crlf"; git -c core.autocrlf=false add -A; git commit -qm crlf
check "a file whose line ends a write would change is refused" 'refused "$F" "differs from HEAD" && cmp -s "$F" "$S/crlf"'
rm -rf .state/workstreams/fix; save uncrlf

# --- the check before writing, fired at planted faults ---
cat > "$S/plant.py" <<'PY'
import importlib.util, sys
script, path, fault = sys.argv[1:4]
spec = importlib.util.spec_from_file_location('rw', script)
rw = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rw)
real = rw.expansion_breach


def planted(old, new, cuts, top):
    i = next(n for n, l in enumerate(new) if rw.NOTE_POINTER_RE.match(l))
    if fault == 'range':
        head, span = new[i].rsplit(' ', 1)
        s, e = span.rstrip('.').split('-')
        new[i] = '%s %d-%s.' % (head, int(s) + 1, e)
    elif fault == 'commit':
        new[i] = new[i].replace(new[i].split(' at ')[1][:12], '0' * 12)
    elif fault == 'kept':
        new[i - 1] += ' and more'
    elif fault == 'prose':
        new[i] = '  a sentence the tool wrote.'
    return real(old, new, cuts, top)


rw.expansion_breach = planted
sys.exit(rw.cmd_elide([path, '--write']))
PY
for f in none range commit kept prose; do
  git checkout -q HEAD -- "$W"
  rc=0; python3 "$S/plant.py" "$SCRIPT" "$W" $f >"$S/out" 2>"$S/err" || rc=$?
  if [ $f = none ]; then
    check "control: with no fault planted the run writes" '[ $rc -eq 0 ] && ! cmp -s "$W" "$B"'
  else
    check "a planted fault ($f) refuses the write" '[ $rc -eq 1 ] && grep -q "refusing to write" "$S/err" && cmp -s "$W" "$B"'
  fi
done
git checkout -q HEAD -- "$W"

rc=0; python3 "$SCRIPT" elide "$W" --keep QA-1 >"$S/out" 2>"$S/err" || rc=$?
check "a --keep that is no task ID is a usage error" '[ $rc -eq 2 ]'
python3 "$SCRIPT" elide "$W" --keep '#QA-99' >"$S/out" 2>"$S/err" || :
check "a --keep naming no completed record says so" 'grep -q "^KEPT #QA-99: no completed record" "$S/out"'

if [ $RESULT -eq 0 ]; then echo "ELIDE ACCEPTANCE: ALL CHECKS PASS"; else echo "ELIDE ACCEPTANCE: FAILURES"; fi
exit $RESULT
