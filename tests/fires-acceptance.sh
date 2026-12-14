#!/bin/sh
# Offline acceptance test for `workstream-record.py fires`: the extract
# skill's firing symptoms as one verdict per workstream. Each symptom
# alone fires and names itself; a workstream with none reports quiet; a
# paused workstream is still measured; the size threshold agrees with
# the session-start hook's (a constant that must agree in two files is
# a fixture, since the hook is sh with no python dependency). The
# non-conforming fixture (a Learning wrapped through its marker, a bare
# marker mention, a wrapped open line) is what the undispositioned
# count reads through.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-record.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-fires-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

mk() { # <type/name> <status> <extra backlog> <learnings> <criteria>
  mkdir -p "$T/.state/workstreams/$1"
  {
    printf -- '---\nname: %s\ntype: %s\nstatus: %s\n---\n## Purpose\nA fixture.\n\n## Backlog\n### Live (LV)\n- [ ] #LV-1: an open task\n' "${1#*/}" "${1%/*}" "$2"
    printf '%b' "$3"
    printf -- '\n## Learnings\n'
    printf '%b' "$4"
    printf -- '\n## Deletion Criteria\n'
    printf '%b' "$5"
  } > "$T/.state/workstreams/$1/workstream.md"
}
TODAY=$(date +%Y-%m-%d)
OLD=$(date -v-45d +%Y-%m-%d 2>/dev/null || date -d '45 days ago' +%Y-%m-%d)

mk feature/quiet active '' "- L1 (2026-01-01): An insight. APPLIED 2026-01-02 to docs/x.md.\n" "- [ ] STANDING: healthy -- HOLDS $TODAY\n"
# One symptom each. The undispositioned case uses the non-conforming
# shape: a wrapped marker on L1 (scored terminal) and a mention on L2
# (undispositioned), plus a wrapped open line.
mk feature/learning active '- [ ] #LV-2: a task wrapped against\nthe convention\n' "- L1 (2026-01-01): An insight whose marker wraps: HANDED\n  OFF 2026-01-02 to feature/quiet.\n- L2 (2026-01-01): The record quotes the two-word \`HANDED OFF\` marker mid-sentence.\n" ''
mk feature/phase active '### Done (DN)\n- [x] #DN-1: done\n- [x] #G-DN: USER CHECKPOINT -- decided\n' '' ''
mk feature/notes active '' '' ''
printf '## Notes\nundispositioned\n' > "$T/.state/workstreams/feature/notes/notes.md"
mk feature/stray active '' '' ''
printf 'x\n' > "$T/.state/workstreams/feature/stray/draft.md"
mk feature/never active '' '' "- [ ] STANDING: never re-checked\n"
mk feature/stale paused '' '' "- [ ] STANDING: re-checked long ago -- HOLDS $OLD\n"
# Stamped NEWEST FIRST: the latest re-check is today, so nothing fires
# (the textually last stamp read it as 45 days old).
mk feature/newest active '' '' "- [ ] STANDING: re-checked today, stamped newest first -- HOLDS $TODAY, HOLDS $OLD\n"
# Re-checked today and found breached: an age alone cannot say so.
mk feature/breach active '' '' "- [ ] STANDING: the inbox stays empty -- FAILS $TODAY: two handoffs untriaged. HOLDS $OLD\n"
mk feature/big active '' '' ''
mk feature/outside active '' '' ''
mk feature/severed active '' "- L1 (2026-01-01): The gate line ends here.\n  rather than the build's counts, an insertion having landed mid-sentence. DROPPED 2026-01-02 as an example.\n- L2 (2026-01-01): A wrapped entry whose line breaks mid\n  sentence and continues lowercase, which is ordinary wrapping. APPLIED 2026-01-02 to docs/x.md.\n" ''
printf -- '\n## Decisions\n- [ ] #LV-9: appended after the Backlog ended\n' >> "$T/.state/workstreams/feature/outside/workstream.md"
# A Deletion Criteria line that OPENS with a task ID is a criterion, not
# an open task outside the Backlog (a fresh workstream's criteria fired
# the symptom within the hour of it shipping).
mk feature/criterion active '' '' "- [ ] #QX-30 in project/other names this workstream as its home, verified at closure\n- [ ] STANDING: healthy -- HOLDS $TODAY\n"
head -c 70000 /dev/zero | tr '\0' 'x' >> "$T/.state/workstreams/feature/big/workstream.md"

python3 "$SCRIPT" fires "$T" > "$T/out.txt"
python3 "$SCRIPT" fires "$T" --json > "$T/out.json"
line() { grep "^feature/$1:" "$T/out.txt"; }
sym() { jq -r ".workstreams[] | select(.workstream == \"feature/$1\") | [.symptoms[].symptom] | join(\"|\")" "$T/out.json"; }

echo "== Sanity"
check "thirteen workstreams, one line each" '[ "$(wc -l < "$T/out.txt" | tr -d " ")" = "13" ]'
check "the big fixture is past 65536 bytes" '[ "$(wc -c < "$T/.state/workstreams/feature/big/workstream.md" | tr -d " ")" -gt 65536 ]'
check "the threshold agrees with the session-start hook (both files carry 65536, and nothing else in the payload does)" \
  '[ "$(grep -rn "65536" "$KIT_DIR/.claude/hooks/session-start.sh" "$KIT_DIR/.claude/scripts" | wc -l | tr -d " ")" = "2" ] && [ "$(jq -r ".threshold_bytes" "$T/out.json")" = "65536" ]'

echo "== Each symptom alone fires and names itself"
check "quiet reports quiet" '[ "$(line quiet)" = "feature/quiet: quiet" ]'
check "learning: undispositioned Learnings 1 (the wrapped marker scored, the mention not)" \
  '[ "$(sym learning)" = "undispositioned Learnings" ] && line learning | grep -q "undispositioned Learnings 1"'
check "phase: completed phase Done (DN)" '[ "$(sym phase)" = "completed phase" ] && line phase | grep -q "completed phase Done (DN)"'
check "notes: notes.md beside the file" '[ "$(sym notes)" = "notes.md beside the file" ]'
check "stray: unknown file in the directory, named" '[ "$(sym stray)" = "unknown file in the directory" ] && line stray | grep -q "draft.md"'
check "never: STANDING criteria never re-checked" '[ "$(sym never)" = "STANDING criteria never re-checked" ]'
check "stale (PAUSED, still measured): STANDING re-check older than the interval, with the date" \
  '[ "$(sym stale)" = "STANDING re-check older than the interval" ] && line stale | grep -q "oldest re-check $OLD"'
check "newest: a criterion stamped newest first is read by its NEWEST date, so nothing fires" '[ "$(line newest)" = "feature/newest: quiet" ]'
check "breach: a criterion whose newest stamp is FAILS fires as breached, with the date" \
  '[ "$(sym breach)" = "STANDING criteria breached at the last re-check" ] && line breach | grep -q "breached at the last re-check 1, FAILS $TODAY"'
check "outside: open task outside Backlog, with its line and ID" '[ "$(sym outside)" = "open task outside Backlog" ] && line outside | grep -q "line $(grep -n "#LV-9" "$T/.state/workstreams/feature/outside/workstream.md" | cut -d: -f1) (#LV-9)"'
check "criterion: a Deletion Criteria line opening with a task ID is quiet, not an open task outside Backlog" '[ "$(line criterion)" = "feature/criterion: quiet" ]'
check "severed: a continuation opening lowercase under a full stop fires with its line; ordinary wrapping (L2) does not" \
  '[ "$(sym severed)" = "severed sentence" ] && line severed | grep -q "line $(grep -n "rather than the build" "$T/.state/workstreams/feature/severed/workstream.md" | cut -d: -f1)$"'
check "big: size, in KB past 64KB" '[ "$(sym big)" = "size" ] && line big | grep -q "past 64KB"'

echo "== The interval and the filter"
check "--interval-days 60 quiets the stale one" \
  '[ "$(python3 "$SCRIPT" fires "$T" --interval-days 60 | grep "^feature/stale:")" = "feature/stale: quiet" ]'
check "naming a workstream measures it alone" \
  '[ "$(python3 "$SCRIPT" fires "$T" feature/phase | wc -l | tr -d " ")" = "1" ]'
rc=0; python3 "$SCRIPT" fires "$T" feature/nowhere >/dev/null 2>&1 || rc=$?
check "naming an absent workstream: exit 2" '[ "$rc" -eq 2 ]'
# Vary one input: disposition L2 in the learning fixture and it goes quiet.
sed -i.bak 's/marker mid-sentence\./marker mid-sentence. DROPPED 2026-01-03 as a duplicate./' "$T/.state/workstreams/feature/learning/workstream.md"
rm -f "$T/.state/workstreams/feature/learning/workstream.md.bak"
check "dating a disposition on L2 turns learning quiet (the wrapped open line is not a symptom)" \
  '[ "$(python3 "$SCRIPT" fires "$T" feature/learning)" = "feature/learning: quiet" ]'

echo "== Exit codes"
rc=0; python3 "$SCRIPT" fires >/dev/null 2>&1 || rc=$?
check "fires with no root: exit 2" '[ "$rc" -eq 2 ]'
rc=0; python3 "$SCRIPT" fires "$T" --interval-days x >/dev/null 2>&1 || rc=$?
check "--interval-days with no number: exit 2" '[ "$rc" -eq 2 ]'

echo "== Severances behind house-style markup fire; clean wrapping does not"
# On 0.11.1 the detector needed the previous line to end in a bare full
# stop and the continuation to open with a bare lowercase letter, so a
# gate line ending `**` hid a severed instruction for two weeks. Built
# from the SHAPE, since both reported instances were repaired in place.
# Severed continuations carry the word SEVERED, clean ones the word CLEAN.
M="$T/markup"
mkdir -p "$M/.state/workstreams/feature/m"
cat > "$M/.state/workstreams/feature/m/workstream.md" <<'FIX'
---
name: m
type: feature
status: active
---
## Purpose
A fixture.

## Backlog
- [ ] #MK-1: an open task

## Learnings
- L1 (2026-01-01): **The gate opens on the user's word.**
  the build waits on it, SEVERED behind a closing bold. DROPPED 2026-01-02.
- L2 (2026-01-01): The note says so (see the record.)
  then carries on, SEVERED behind a closing parenthesis. DROPPED 2026-01-02.
- L3 (2026-01-01): The sender wrote "it holds."
  and the rest follows, SEVERED behind a closing quote. DROPPED 2026-01-02.
- L4 (2026-01-01): The count was right.
  **now** the rest, SEVERED before an opening bold. DROPPED 2026-01-02.
- L5 (2026-01-01): The record was read.
  [see the tag] for the rest, SEVERED before an opening bracket. DROPPED 2026-01-02.
- L6 (2026-01-01): **A sentence ends at the wrap.**
  The next one opens with a capital, CLEAN. DROPPED 2026-01-02.
- L7 (2026-01-01): A sentence whose line breaks mid
  clause and continues lowercase, CLEAN ordinary wrapping. DROPPED 2026-01-02.
- L8 (2026-01-01): The sweep ran over every file.
  `rg` returns nothing when the path is wrong, a CLEAN sentence opening with a command. DROPPED 2026-01-02.
- L9 (2026-01-01): Two options were weighed.
  (a) the first, a CLEAN enumeration. DROPPED 2026-01-02.
- L10 (2026-01-01): A third was added later.
  **(c), added at D3:** a CLEAN bold-wrapped enumeration. DROPPED 2026-01-02.
- L11 (2026-01-01): The task finished.
  (done 2026-01-02, a CLEAN parenthetical completion note) DROPPED 2026-01-02.
- L12 (2026-01-01): The first reading stood.
  ~~the old reading~~ is CLEAN struck text. DROPPED 2026-01-02.
FIX
MW="$M/.state/workstreams/feature/m/workstream.md"
expect=$(grep -n 'SEVERED' "$MW" | cut -d: -f1 | sed 's/^/line /' | paste -sd, - | sed 's/,/, /g')
check "the fixture holds five severed continuations and seven clean ones" \
  '[ "$(grep -c SEVERED "$MW")" = 5 ] && [ "$(grep -c CLEAN "$MW")" = 7 ]'
check "markup: exactly the five severed lines fire, none of the clean ones" \
  '[ "$(python3 "$SCRIPT" fires "$M" --json | jq -r ".workstreams[0].symptoms[] | select(.symptom == \"severed sentence\") | .detail")" = "$expect" ]'

echo "== A closing workstream's size is carried to its tag, not drained"
# On 0.11.5 the size symptom and the hook's SIZE line sent a workstream
# whose remaining work was its Completion phase into a drain, which thins
# the record its closure tag keeps. Closing reads: not maintain, the CL
# phase open, and nothing else open or every non-STANDING criterion met.
C="$T/closing"
mkc() { # <type/name> <extra backlog> <criteria>
  mkdir -p "$C/.state/workstreams/$1"
  {
    printf -- '---\nname: %s\ntype: %s\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n' "${1#*/}" "${1%/*}"
    printf '%b' "$2"
    printf -- '### Completion (CL)\n- [ ] #CL-1: Disposition all Learnings\n- [ ] #CL-2: Verify deletion criteria\n\n## Deletion Criteria\n'
    printf '%b' "$3"
    head -c 70000 /dev/zero | tr '\0' 'x'
    printf '\n'
  } > "$C/.state/workstreams/$1/workstream.md"
}
mkc feature/clonly '### Live (LV)\n- [x] #LV-1: done\n\n' '- [ ] A condition not yet met.\n'
mkc feature/clcrit '### Live (LV)\n- [ ] #LV-1: an unrelated open item\n\n' '- [x] A condition met.\n- [ ] STANDING: a health condition. HOLDS 2026-01-01.\n'
mkc feature/plain '### Live (LV)\n- [ ] #LV-1: an open task\n\n' '- [x] A condition met.\n- [ ] A condition not yet met.\n'
mkc maintain/never '### Live (LV)\n- [ ] #LV-1: an open task\n\n' '- [x] STANDING: a health condition. HOLDS 2026-01-01.\n'
cline() { python3 "$SCRIPT" fires "$C" | grep "^$1:"; }
check "the four fixtures are past the size line and carry an open CL phase" \
  '[ "$(for f in "$C"/.state/workstreams/*/*/workstream.md; do [ "$(wc -c < "$f")" -gt 65536 ] && grep -q "^- \[ \] #CL-1" "$f" && echo y; done | grep -c y)" = 4 ]'
check "clonly (only Completion open): size says carry it to the closure tag" \
  'cline feature/clonly | grep -q "closing (only its Completion phase is open): carry the size to the closure tag"'
check "clcrit (an unrelated item open, every non-STANDING criterion met): closing too" \
  'cline feature/clcrit | grep -q "closing (every deletion criterion is met)"'
check "plain (an unmet criterion): the size advice is unchanged" \
  'cline feature/plain | grep -q "size [0-9]*KB past 64KB" && ! cline feature/plain | grep -q closing'
check "never (maintain, a ticked STANDING criterion): never closing" \
  'cline maintain/never | grep -q "size [0-9]*KB past 64KB" && ! cline maintain/never | grep -q closing'
HOOK="$KIT_DIR/.claude/hooks/session-start.sh"
for w in feature/clcrit feature/plain maintain/never; do
  printf -- '---\nworkstream: %s\ntask: none\n---\n## Now\nx\n' "$w" > "$C/.state/ACTIVE.md"
  CLAUDE_PROJECT_DIR="$C" sh "$HOOK" </dev/null 2>/dev/null | grep '^SIZE: ' > "$C/size-$(basename "$w").txt" || true
done
check "the hook's SIZE line for clcrit says the workstream is closing and not to drain" \
  'grep -q "the workstream is closing. Carry the size to its closure tag" "$C/size-clcrit.txt" && ! grep -q "Drain it" "$C/size-clcrit.txt"'
check "the hook's SIZE line for plain and for the maintain workstream still says drain" \
  'grep -q "Drain it with /workstream-extract" "$C/size-plain.txt" && grep -q "Drain it with /workstream-extract" "$C/size-never.txt"'

echo "== A deferred Learning is checked against what it waits on"
# Ten deferred Learnings in one file read clean, eight of them queued for
# a task ticked the day they were written; one held for a task in a
# paused workstream. Each shape gets its own entry; L5 and L6 are the
# controls that must stay quiet.
H="$T/hosts"
mkdir -p "$H/.state/workstreams/feature/d" "$H/.state/workstreams/feature/p" "$H/.state/workstreams/feature/c"
cat > "$H/.state/workstreams/feature/p/workstream.md" <<'FIX'
---
name: p
type: feature
status: paused
---
## Backlog
### Build (QP)
- [ ] #QP-1: a task in a paused workstream
- [x] #QP-2: a ticked task elsewhere
FIX
cat > "$H/.state/workstreams/feature/d/workstream.md" <<'FIX'
---
name: d
type: feature
status: active
---
## Backlog
### Build (QD)
- [x] #QD-1: a ticked task here
- [ ] #QD-2: an open task here

## Learnings
- L1 (2026-01-01): Waits on a ticked task. QUEUED 2026-01-02 for #QD-1 (the ticked one).
- L2 (2026-01-01): Waits on a paused workstream. QUEUED 2026-01-02 for #QP-1 in feature/p (the paused one).
- L3 (2026-01-01): Waits on nothing. QUEUED 2026-01-02.
- L4 (2026-01-01): Found at #QP-2 in feature/p (provenance). PENDING 2026-01-02: awaits the user's go.
- L5 (2026-01-01): Waits on a live task. QUEUED 2026-01-02 for #QD-2 (the open one).
- L6 (2026-01-01): Its host is named earlier. Target: #QD-2 (the open one). QUEUED 2026-01-02.

## Open Questions
- OQ-1: Settled by a ticked task? (resolve at #QD-1, the ticked one; #QD-1 again)
- OQ-2: Decided by nobody?
- OQ-3: Still live? (resolve at #QD-2, the open one)
- OQ-4: ~~Already answered?~~ RESOLVED 2026-01-03 via #QD-1: yes.
FIX
cat > "$H/.state/workstreams/feature/c/workstream.md" <<'FIX'
---
name: c
type: feature
status: active
---
## Backlog
### Completion (CL)
- [ ] #CL-1: close the workstream

## Learnings
- L1 (2026-01-01): Held to the end. QUEUED 2026-01-02 for #CL-1 (the closure).

## Deletion Criteria
- [x] A condition met.
FIX
hline() { python3 "$SCRIPT" fires "$H" | grep "^$1:"; }
check "a deferral whose host is ticked fires, naming the task" 'hline feature/d | grep -q "L1 (#QD-1 is ticked)"'
check "a deferral whose host sits in a paused workstream fires, naming the home" 'hline feature/d | grep -q "L2 (#QP-1 in feature/p sits in a paused workstream)"'
check "a deferral naming no task fires" 'hline feature/d | grep -q "L3 (names no task)"'
check "a deferral naming no task, its entry citing only a closed task, says so" \
  'hline feature/d | grep -q "L4 (its deferral names no task, and every task the entry names is closed: #QP-2)"'
check "controls: a live host, in the marker sentence or earlier in the entry, stays quiet" '! hline feature/d | grep -q "L5 (\|L6 ("'
check "an unresolved Open Question whose resolving task is ticked fires, listing a task named twice once, and one naming no task" \
  'hline feature/d | grep -q "Open Questions no live task resolves OQ-1 (every task it names is closed: #QD-1), OQ-2 (names no resolving task)$\|Open Questions no live task resolves OQ-1 (every task it names is closed: #QD-1), OQ-2 (names no resolving task);"'
check "controls: a question a live task resolves, and a resolved one, stay quiet" '! hline feature/d | grep -q "OQ-3\|OQ-4"'
check "a closing workstream lists every deferred Learning to route" \
  'hline feature/c | grep -q "deferred Learnings in a closing workstream 1 (L1): route each before the file is archived"'

echo "== Open tasks dated ahead"
# A hard date in an open task sits on neither the critical path nor
# ACTIVE.md's Next; fires lists each with its nearest future date after
# `before` or `by`, nearest first. Past dates are provenance.
SOON=$(date -v+5d +%Y-%m-%d 2>/dev/null || date -d '5 days' +%Y-%m-%d)
LATER=$(date -v+40d +%Y-%m-%d 2>/dev/null || date -d '40 days' +%Y-%m-%d)
mk feature/dated active "- [ ] #DA-1: re-auth the node keys before they expire on $LATER\n- [ ] #DA-2: an open task\n  NOTE: the token is due by $SOON at noon.\n- [ ] #G-DA: USER CHECKPOINT -- send the draft to review by $LATER\n- [ ] #DA-3: decided by D2 on 2020-01-01, a past date\n- [ ] #DA-4: ~~due before $SOON~~ no longer dated\n- [ ] #DA-5: a future date with no deadline word, $SOON\n- [x] #DA-6: done before $SOON\n" '' ''
dline() { python3 "$SCRIPT" fires "$T" | grep "^feature/dated:"; }
check "open tasks and gates dated ahead are listed, nearest first, a note line's date included" \
  'dline | grep -q "open tasks dated ahead #DA-2 by $SOON (5d), #DA-1 by $LATER (40d), #G-DA by $LATER (40d)$"'
check "controls: a past date, a struck date, a date with no before or by, and a ticked task are not listed" \
  '! dline | grep -q "#DA-3\|#DA-4\|#DA-5\|#DA-6"'
check "a workstream with no dated open task carries no such symptom" '! python3 "$SCRIPT" fires "$T" | grep "^feature/quiet:" | grep -q "dated ahead"'

echo "== A size the user decided to leave (size_ack)"
# Nine of one project's twenty workstreams carried SIZE, each decided;
# `size_ack: <date>` quiets it for 30 days or a quarter's growth past the
# size at the last commit on or before the date. The hook reads the same.
A="$T/ack"; mkdir -p "$A/.state/workstreams/feature/big" && cd "$A" && git init -q -b main && git config user.email f@example.invalid && git config user.name F && git config commit.gpgsign false
HOOK="$KIT_DIR/.claude/hooks/session-start.sh"
OLDACK=$(date -v-40d +%Y-%m-%d 2>/dev/null || date -d '40 days ago' +%Y-%m-%d)
bigfile() { # <size_ack value or empty> <padding lines>
  { printf -- '---\nname: big\ntype: feature\nstatus: active\n'; [ -n "$1" ] && printf 'size_ack: %s\n' "$1"; printf -- '---\n## Purpose\nBig.\n\n## Backlog\n### Live (LV)\n- [ ] #LV-1: open\n\n## Notes\n'
    i=0; while [ "$i" -lt "$2" ]; do echo "padding line $i, long enough to make the file outgrow the size threshold quickly."; i=$((i + 1)); done; } > "$A/.state/workstreams/feature/big/workstream.md"; }
printf -- '---\nworkstream: feature/big\ntask: none\n---\n## Now\nx\n' > "$A/.state/ACTIVE.md"
bigfile "$TODAY" 900 && git add -A && git commit -q -m big
check "fixture: the file is past the size threshold" '[ "$(wc -c < "$A/.state/workstreams/feature/big/workstream.md")" -gt 65536 ]'
check "a size acknowledged today does not fire size" '! python3 "$SCRIPT" fires "$A" | grep -q "size [0-9]*KB past"'
check "and the hook shows SIZE-ACK, not SIZE, and no SIZE line" \
  'CLAUDE_PROJECT_DIR="$A" sh "$HOOK" > "$T/ack.txt"; grep -q "feature/big .* SIZE-ACK" "$T/ack.txt" && ! grep -q "^SIZE: workstream.md" "$T/ack.txt"'
bigfile "$TODAY" 1200
check "grown more than a quarter past its size at the acknowledgement, it fires again" 'python3 "$SCRIPT" fires "$A" | grep -q "size [0-9]*KB past"'
check "and the hook says SIZE again" 'CLAUDE_PROJECT_DIR="$A" sh "$HOOK" | grep -q "^SIZE: workstream.md"'
bigfile "$OLDACK" 900
check "an acknowledgement older than 30 days no longer holds" 'python3 "$SCRIPT" fires "$A" | grep -q "size [0-9]*KB past"'
cd "$T"

echo
if [ "$RESULT" -eq 0 ]; then echo "FIRES ACCEPTANCE: ALL CHECKS PASS"; else echo "FIRES ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
