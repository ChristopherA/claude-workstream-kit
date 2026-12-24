#!/bin/sh
# Offline acceptance test for workstream-rewrite.py as a whole and for its
# `reflow`: the retired sub-commands stop and name what to use instead,
# the usage exits hold, and reflow rewraps one paragraph or refuses.
# elide, rotate and archive each have a suite of their own.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-rewrite.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-rewrite-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

echo "== retired sub-commands: the old name stops and names the replacement"
# A project's own notes, skill text or habit may still call one. The file
# is one elide would change, so an untouched file is the stop, not a
# record with nothing to do.
RT="$T/retired.md"
LONG=$(awk 'BEGIN { for (i = 0; i < 60; i++) printf "evidence " }')
{
  printf -- '---\nname: rt\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Work (RF)\n'
  printf -- '- [x] #RF-1: Build the widget.\n  DONE 2026-01-02 at 0ab12cd: built. %s\n' "$LONG"
  printf -- '\n## Decisions\n### D1 (2026-01-01): A call\nThe call.\n\nWhy: %s\n' "$LONG"
  printf -- '\n## Learnings\n- L1 (2026-01-01): An insight. More of it. APPLIED 2026-01-02 to docs/x.md.\n'
} > "$RT"
cp "$RT" "$T/retired-before.md"
git -C "$T" init -q
git -C "$T" -c user.email=fixture@example.invalid -c user.name=Fixture add retired.md
git -C "$T" -c user.email=fixture@example.invalid -c user.name=Fixture -c commit.gpgsign=false commit -q -m fixture
check "fixture: elide would change this file (control)" \
  "python3 \"\$SCRIPT\" elide \"\$RT\" | grep -q '^ELIDED #RF-1: '"
retired() { # <old name> <what the message must name> <its old options>...
  old=$1; want=$2; shift 2
  rc=0; python3 "$SCRIPT" "$old" "$RT" --write "$@" >"$T/rt-o.txt" 2>"$T/rt-e.txt" || rc=$?
  check "$old with its old options: exit 2, nothing on stdout, the file unchanged" \
    "[ $rc -eq 2 ] && [ ! -s \"\$T/rt-o.txt\" ] && cmp -s \"\$RT\" \"\$T/retired-before.md\""
  for w in $want; do
    check "$old names $w as the one to use, in place of the usage text" \
      "grep -q '\`$old\` is retired, nothing written: use .*\`$w[ \`]' \"\$T/rt-e.txt\" && ! grep -q '^Usage:' \"\$T/rt-e.txt\""
  done
  rc=0; python3 "$SCRIPT" "$old" >/dev/null 2>"$T/rt-e.txt" || rc=$?
  check "$old alone stops the same way" "[ $rc -eq 2 ] && grep -q '\`$old\` is retired' \"\$T/rt-e.txt\""
}
retired records "elide rotate" --date 2026-05-05
retired decisions rotate --decisions D1 --release v0.1.0
retired learnings rotate --keep L1
check "each replacement named is a sub-command the script has" \
  "for w in elide rotate; do python3 \"\$SCRIPT\" --help | grep -q \"workstream-rewrite.py \$w \" || exit 1; done"
check "the forwarding script the kit once shipped is not in the payload" \
  '[ ! -e "$KIT_DIR/.claude/scripts/condense-completed-records.py" ]'

echo "== usage exits"
rc=0; python3 "$SCRIPT" >/dev/null 2>"$T/u-e.txt" || rc=$?
check "no sub-command: exit 2, the live ones listed and no retired one" \
  "[ $rc -eq 2 ] && grep -q 'sub-command required: elide, rotate, archive, reflow$' \"\$T/u-e.txt\""
rc=0; python3 "$SCRIPT" condense "$RT" >/dev/null 2>"$T/u-e.txt" || rc=$?
check "a name the script never had: exit 2 with the usage, not a retirement" \
  "[ $rc -eq 2 ] && grep -q 'sub-command required' \"\$T/u-e.txt\" && ! grep -q 'is retired, nothing' \"\$T/u-e.txt\""
rc=0; python3 "$SCRIPT" elide "$T/absent.md" >/dev/null 2>&1 || rc=$?
check "an unreadable file: exit 2" "[ $rc -eq 2 ]"
rc=0; python3 "$SCRIPT" elide "$RT" --bogus >/dev/null 2>&1 || rc=$?
check "an unknown option: exit 2" "[ $rc -eq 2 ]"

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
# A list with no blank line between its items is one run of lines, and a
# one-word edit to one entry once rewrapped every entry in it.
RL="$T/reflow-list.md"
cat > "$RL" <<'FIX'
## Learnings
- L1 (2026-01-01): the first entry is short
  and wraps early.
- L2 (2026-01-01): the second entry also
  wraps early and holds a phrase
  of its own.
- L3 (2026-01-01): the third entry is short
  and wraps early.
FIX
cp "$RL" "$T/reflow-list-original.md"
others() { sed '/^- L2 /,/^- L3 /{/^- L3 /!d;}' "$1"; }
for how in "--at 'holds a phrase of its own'" "--line 5"; do
  cp "$T/reflow-list-original.md" "$RL"
  rc=0; eval "python3 \"\$SCRIPT\" reflow \"\$RL\" $how --write" >"$T/rf.txt" 2>&1 || rc=$?
  check "reflow $how in a list rewraps that item alone and reports its lines" \
    "[ \"\$rc\" -eq 0 ] && grep -q '^reflow: lines 4-6, 3 line(s) -> 2;' \"\$T/rf.txt\" && grep -qx '  phrase of its own\.' \"\$RL\" && [ \"\$(others \"\$RL\")\" = \"\$(others \"\$T/reflow-list-original.md\")\" ]"
done
cp "$T/reflow-list-original.md" "$RL"
rc=0; python3 "$SCRIPT" reflow "$RL" --at "wraps early. - L2 (2026-01-01)" --write >/dev/null 2>"$T/rf-e.txt" || rc=$?
check "a phrase running across two items is refused (exit 1) and says so" \
  "[ \"\$rc\" -eq 1 ] && grep -q 'runs across two list items in lines 2-8' \"\$T/rf-e.txt\" && cmp -s \"\$RL\" \"\$T/reflow-list-original.md\""
rc=0; python3 "$SCRIPT" reflow "$RL" --at "and wraps early." --write >/dev/null 2>"$T/rf-e.txt" || rc=$?
check "a phrase two items of one list hold is refused (exit 1), each item's lines named" \
  "[ \"\$rc\" -eq 1 ] && grep -q 'held by 2 paragraph(s) or list item(s): lines 2-3, 7-8;' \"\$T/rf-e.txt\" && cmp -s \"\$RL\" \"\$T/reflow-list-original.md\""

# A code span split across two lines is missed by a search for it.
RS="$T/reflow-span.md"
LONGSPAN='`sh scripts/check.sh --range origin/main..HEAD --report out.txt --quiet --strict`'
cat > "$RS" <<FIX
## Decisions
The command to run before anything else in this step is \`git stash
push -u\`, and it is run once.

Then a longer one: $LONGSPAN, on a line to itself.

An odd \` mark leaves no span to trust, so this text breaks at any space it \`needs to\` as before.

$A30 aaaaaaaaaaaaaaaaaaaaaa \`x yyyyyyyyyyyy\` - a dash after a span at the line end.

- $LONGSPAN opens this item, so the marker shares its line.

- $LONGSPAN - a dash after a span that fills the line.

Run $LONGSPAN 2. and a number after one.

A search for \`grep '^    four'\` keeps the four spaces it is looking for, whatever the wrap does.

A span holding a backtick, as in the four words of \`\`one \` two three\`\`, is closed by as many as opened it.
FIX
span() { rc=0; python3 "$SCRIPT" reflow "$RS" --at "$1" --write >"$T/rf.txt" 2>&1 || rc=$?; }
span "The command to run"
check "a code span split across two lines is joined, and lands whole on one" \
  "[ \"\$rc\" -eq 0 ] && grep -qF '\`git stash push -u\`' \"\$RS\""
cp "$RS" "$T/reflow-span-1.md"; span "The command to run"
check "... and a second run changes nothing" "[ \"\$rc\" -eq 0 ] && grep -qx 'NO CHANGE' \"\$T/rf.txt\" && cmp -s \"\$RS\" \"\$T/reflow-span-1.md\""
span "Then a longer one"
check "a span longer than the line has a line to itself" "[ \"\$rc\" -eq 0 ] && grep -qxF -- \"\$LONGSPAN,\" \"\$RS\""
span "leaves no span to trust"
check "text with an odd count of backticks breaks at every space, none past 70 columns" \
  "[ \"\$rc\" -eq 0 ] && [ \"\$(sed -n '/^An odd/,/^\$/p' \"\$RS\" | awk 'length > 70' | wc -l)\" -eq 0 ]"
span "after a span at the line end"
check "a break moved back off a dash takes the whole span with it" \
  "[ \"\$rc\" -eq 0 ] && grep -q '^\`x yyyyyyyyyyyy\` - a dash' \"\$RS\" && ! grep -q '^- a dash' \"\$RS\""
span "so the marker shares its line"
check "an item opening on a span longer than the line keeps its marker beside it" \
  "[ \"\$rc\" -eq 0 ] && grep -qxF -- \"- \$LONGSPAN\" \"\$RS\""
span "a dash after a span that fills"
check "a dash after a span that fills the line stays on that line, not refused" \
  "[ \"\$rc\" -eq 0 ] && grep -qxF -- \"- \$LONGSPAN -\" \"\$RS\" && grep -qx '  a dash after a span that fills the line\.' \"\$RS\""
span "and a number after one"
check "... and so does a number that would read as a list marker" \
  "[ \"\$rc\" -eq 0 ] && grep -qxF -- \"\$LONGSPAN 2.\" \"\$RS\""
span "keeps the four spaces"
check "the spaces inside a code span are kept as written" "[ \"\$rc\" -eq 0 ] && grep -qF \"'^    four'\" \"\$RS\""
span "is closed by as many as opened it"
check "a double-backtick span holding a backtick lands whole on one line" "[ \"\$rc\" -eq 0 ] && grep -qF '\`\`one \` two three\`\`' \"\$RS\""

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
# A number and a closing parenthesis opens a list item to a renderer, so a
# wrapped `(step 1)` may not put `1) ` at the head of a line.
RP="$T/reflow-paren.md"
printf '%s\n' '## Now' '' "The plan reads the first file and then notes that belong with it (step" '1) and then the second one, which is short.' > "$RP"
rc=0; python3 "$SCRIPT" reflow "$RP" --at "The plan reads" --write >"$T/rf.txt" 2>&1 || rc=$?
check "a rewrap opens no continuation line on 1) and moves the break back a word" \
  '[ "$rc" -eq 0 ] && ! grep -qE "^[0-9]+[)] " "$RP" && grep -qxF "(step 1) and then the second one, which is short." "$RP"'
cp "$RP" "$T/reflow-paren-1.md"; python3 "$SCRIPT" reflow "$RP" --at "The plan reads" --write >"$T/rf.txt" 2>&1
check "... and a second run changes nothing" 'grep -qx "NO CHANGE" "$T/rf.txt" && cmp -s "$RP" "$T/reflow-paren-1.md"'
printf '%s\n' '## Now' '' "$(printf 'w%.0s' $(seq 1 72)) - 1) two" 'markers in a row.' > "$RP"
rc=0; python3 "$SCRIPT" reflow "$RP" --at "markers in a row" --write >"$T/rf.txt" 2>&1 || rc=$?
check "two markers after a word longer than the line both go up to it" \
  '[ "$rc" -eq 0 ] && grep -q "^w* - 1)$" "$RP" && grep -qx "two markers in a row." "$RP"'
rc=0; python3 "$SCRIPT" reflow "$RW" >/dev/null 2>&1 || rc=$?
rc2=0; python3 "$SCRIPT" reflow "$RW" --line 7 --at x >/dev/null 2>&1 || rc2=$?
check "reflow with neither --line nor --at, or with both: exit 2" '[ "$rc" -eq 2 ] && [ "$rc2" -eq 2 ]'

echo
if [ "$RESULT" -eq 0 ]; then echo "REWRITE ACCEPTANCE: ALL CHECKS PASS"; else echo "REWRITE ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
