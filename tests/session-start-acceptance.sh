#!/bin/sh
# Offline acceptance test for the session-start hook's signals: the
# open-task count, the substantive-change dates, the roster with its type
# column, the paused and ghost rows, the dated gate marker read over a
# wrapped gate block, the named inbox, and the installed-versus-checkout
# kit version line. Fast and self-contained -- it builds a fixture repo and
# fires the hook against it, so a release can verify these without the
# three-session va3 run.
#
# Every check is fired red-then-green where a branch has two sides: a
# detector that has never run against a case it must match has not been
# tested. Where the fixture is clean of a case by construction (this
# project has no ghost directory), the fixture PLANTS one.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
HOOK="$KIT_DIR/.claude/hooks/session-start.sh"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-hook-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

NOW=$(date +%s)
OLD=$((NOW - 40 * 86400))
OLDER=$((NOW - 100 * 86400))

commit_at() { # <epoch> <message>
  git add -A
  GIT_COMMITTER_DATE="@$1 +0000" GIT_AUTHOR_DATE="@$1 +0000" git commit -q -m "$2"
}

mk_ws() { # <path> <type> <status> <open-tasks> <gates> <criteria>
  mkdir -p "$(dirname "$1")"
  {
    echo "---"
    echo "name: $(basename "$(dirname "$1")")"
    echo "type: $2"
    echo "status: $3"
    # Deliberately wrong: the hook must NOT read this field.
    echo "updated: 2020-01-01"
    echo "---"
    echo "## Purpose"
    echo "A fixture workstream whose purpose paragraph is prose that"
    echo "a reflow may rewrap without changing any task."
    echo
    echo "## Backlog"
    i=1; while [ "$i" -le "$4" ]; do echo "- [ ] #BD-$i: task $i"; i=$((i + 1)); done
    i=1; while [ "$i" -le "$5" ]; do echo "- [ ] #G-B$i: USER CHECKPOINT -- gate $i"; i=$((i + 1)); done
    echo "- [x] #BD-99: a done task"
    echo
    echo "## Deletion Criteria"
    i=1; while [ "$i" -le "$6" ]; do echo "- [ ] criterion $i"; i=$((i + 1)); done
  } > "$1"
}

# Insert backlog lines INSIDE the Backlog: mk_ws writes Deletion Criteria
# last, so a plain >> append lands outside the section, which the record
# script's fires names as a symptom (an open task outside Backlog).
ins_backlog() { # <file> <text, \n-separated>
  awk -v add="$2" '/^## Deletion Criteria$/ { print add; print "" } { print }' "$1" > "$1.tmp" && mv "$1.tmp" "$1"
}

echo "== Setup: fixture project at $T"
mkdir -p "$T/.state/handoffs" "$T/.claude"
cd "$T"
git init -q -b main
git config user.name "kit tests"; git config user.email "tests@example.invalid"
git config commit.gpgsign false

mk_ws "$T/.state/workstreams/project/alpha/workstream.md"  project  active 3 1 2
mk_ws "$T/.state/workstreams/project/beta/workstream.md"   project  active 2 0 1
mk_ws "$T/.state/workstreams/maintain/gamma/workstream.md" maintain active 1 0 0
# delta: paused, old, names no resume trigger. epsilon: paused, old, and
# its pause says what resumes it. zeta: frontmatter says done, directory
# still present -- the planted ghost.
mk_ws "$T/.state/workstreams/feature/delta/workstream.md"   feature paused 1 0 0
mk_ws "$T/.state/workstreams/feature/epsilon/workstream.md" feature paused 1 0 0
# epsilon's trigger sits in the Purpose, where the hook reads for one;
# delta carries the word in a Learning, which must NOT count as a trigger.
sed 's/^a reflow may rewrap without changing any task\.$/&\
Paused; resume when the upstream API ships./' \
  "$T/.state/workstreams/feature/epsilon/workstream.md" > "$T/e.tmp"
mv "$T/e.tmp" "$T/.state/workstreams/feature/epsilon/workstream.md"
printf '\n## Learnings\n- L1 (2026-01-01): resuming a paused build re-reads the whole record; re-open only with the record drained.\n' \
  >> "$T/.state/workstreams/feature/delta/workstream.md"
mk_ws "$T/.state/workstreams/project/zeta/workstream.md"    project done   0 0 0
# The ledger records beta as closed while beta's directory is present --
# the other half of the ghost check.
cat > "$T/.state/workstreams/ARCHIVE.md" <<'LED'
# Archive
- 2026-01-01 project/beta -- closed in the ledger, directory left behind (tag: ws/beta)
- 2026-01-01 project/beta-prime -- a name that shares a prefix and must not match beta (tag: ws/beta-prime)
LED
# beta is oversized: the SIZE signal must reach an UNPOINTED workstream.
# Pad to a MEASURED size, never a guessed line count: 900 lines landed 846
# bytes short of the 65536 threshold and the SIZE check silently did not fire.
while [ "$(wc -c < "$T/.state/workstreams/project/beta/workstream.md" | tr -d ' ')" -lt 70000 ]; do
  echo "padding -- a completion note is one line however long it runs." >> "$T/.state/workstreams/project/beta/workstream.md"
done

cat > "$T/.state/ACTIVE.md" <<'ACT'
---
workstream: project/alpha
task: "#BD-1 - first task"
updated: 2020-01-01
---
## Now
Fixture.
ACT

# alpha carries two STANDING criteria: one stamped HOLDS today, one never
# re-checked. Neither is unmet.
cat >> "$T/.state/workstreams/project/alpha/workstream.md" <<EOF
- [ ] STANDING: the inbox stays empty -- HOLDS $(date +%Y-%m-%d)
- [ ] STANDING: no orphaned Learnings
EOF

# alpha's second gate carries a capitalised MENTION of the marker with no
# date, inside the Backlog (an append would land under Deletion Criteria).
sed 's/^- \[ \] #G-B1: USER CHECKPOINT -- gate 1$/&\
- [ ] #G-BM: USER CHECKPOINT -- build note: the wrap sentence and the SATISFIED sentence quoted/' \
  "$T/.state/workstreams/project/alpha/workstream.md" > "$T/a.tmp"
mv "$T/a.tmp" "$T/.state/workstreams/project/alpha/workstream.md"
commit_at "$NOW" 'fixture'

# gamma, delta and epsilon are committed back in time, so age fires for
# them and nothing else. gamma also carries a gate decided in the record
# and never presented, its dated marker on the THIRD line of a wrapped
# gate block (the GATE-READY green side, wrapped); beta carries a gate
# whose lower-case "satisfied" is ordinary prose (a red side; alpha's
# mention above is the other).
ins_backlog "$T/.state/workstreams/maintain/gamma/workstream.md" "- [ ] #BD-2: another\n- [x] #BD-9: a task ticked back then"
ins_backlog "$T/.state/workstreams/maintain/gamma/workstream.md" "- [ ] #G-BX: USER CHECKPOINT -- the release gate, whose line wraps over\nseveral lines because the agenda accreted; the exit criterion is\nSATISFIED 2026-01-01 and it has not yet been presented"
ins_backlog "$T/.state/workstreams/project/beta/workstream.md" "- [ ] #G-BB: USER CHECKPOINT -- once the user is satisfied with the draft"
# beta's second gate carries the marker as the TAIL of a longer word, dated:
# a word boundary the record script has and the hook's awk lacked.
ins_backlog "$T/.state/workstreams/project/beta/workstream.md" "- [ ] #G-BP: USER CHECKPOINT -- the draft is UNSATISFIED 2026-01-01 pending the review"
commit_at "$OLD" 'age gamma'
ins_backlog "$T/.state/workstreams/feature/delta/workstream.md" "- [ ] #BD-2: another\n- [x] #BD-9: a task ticked back then"
ins_backlog "$T/.state/workstreams/feature/epsilon/workstream.md" "- [ ] #BD-2: another\n- [x] #BD-9: a task ticked back then"
commit_at "$OLDER" 'age delta and epsilon'
# A whitespace-only reflow of gamma's prose, committed NOW: no checkbox
# or Decision changed, so gamma's age must NOT reset.
sed 's/^a reflow may rewrap without changing any task\.$/a reflow may rewrap\nwithout changing any task./' \
  "$T/.state/workstreams/maintain/gamma/workstream.md" > "$T/g.tmp"
mv "$T/g.tmp" "$T/.state/workstreams/maintain/gamma/workstream.md"
commit_at "$NOW" 'reflow gamma prose'

OUT=$(CLAUDE_PROJECT_DIR="$T" sh "$HOOK")
printf '%s\n' "$OUT" > "$T/out.txt"

echo "== The open count anchors on the task-ID form"
# 3 tasks + 2 gates = 5 backlog lines; the 2 criteria are excluded, not folded in.
check "open tasks excludes Deletion Criteria (5, not 7)" \
  "grep -q 'open tasks: 5,' \"\$T/out.txt\""
check "criteria reported separately (2), the STANDING lines not among them" \
  "grep -q 'unmet criteria: 2,' \"\$T/out.txt\" && ! grep -q 'unmet criteria: 4' \"\$T/out.txt\""
check "standing criteria reported apart, naming how many were never re-checked" \
  "grep -q 'standing: 2 (1 never re-checked)' \"\$T/out.txt\""
# Vary the input: stamp the unchecked one, and the report turns into an age.
sed "s/^- \[ \] STANDING: no orphaned Learnings\$/& -- HOLDS $(date +%Y-%m-%d)/" \
  "$T/.state/workstreams/project/alpha/workstream.md" > "$T/a.tmp"
mv "$T/a.tmp" "$T/.state/workstreams/project/alpha/workstream.md"
check "every STANDING line stamped: the report gives the oldest re-check's age" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'standing: 2 (oldest re-check 0d ago)'"
# Vary again: add an OLDER stamp after today's on one line (newest first).
# The latest re-check is still today, so the age must not move.
sed "s/^\(- \[ \] STANDING: no orphaned Learnings -- HOLDS $(date +%Y-%m-%d)\)\$/\1, HOLDS 2020-01-01/" \
  "$T/.state/workstreams/project/alpha/workstream.md" > "$T/a.tmp"
mv "$T/a.tmp" "$T/.state/workstreams/project/alpha/workstream.md"
check "fixture: one STANDING line is stamped newest first" \
  "grep -q '^- \\[ \\] STANDING: no orphaned Learnings -- HOLDS $(date +%Y-%m-%d), HOLDS 2020-01-01\$' \"\$T/.state/workstreams/project/alpha/workstream.md\""
check "stamped newest first: the age is still today's, not 2020's" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'standing: 2 (oldest re-check 0d ago)'"
# And a breach: the newest stamp on the other line becomes FAILS today.
sed "s/^- \[ \] STANDING: the inbox stays empty -- HOLDS \(.*\)\$/- [ ] STANDING: the inbox stays empty -- FAILS $(date +%Y-%m-%d), HOLDS \1/" \
  "$T/.state/workstreams/project/alpha/workstream.md" > "$T/a.tmp"
mv "$T/a.tmp" "$T/.state/workstreams/project/alpha/workstream.md"
check "a line whose newest stamp is FAILS is reported breached beside the age" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'standing: 2 (oldest re-check 0d ago, 1 breached at the last re-check)'"
# A ticked criterion whose newest stamp is FAILS: counted on the same line.
printf -- '- [x] The docs are published -- FAILS %s, HOLDS 2020-01-01\n' "$(date +%Y-%m-%d)" >> "$T/.state/workstreams/project/alpha/workstream.md"
check "a ticked criterion whose newest stamp is FAILS is reported failing" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q '1 breached at the last re-check), 1 other criteria failing at their newest stamp)'"
sed '/^- \[x\] The docs are published -- FAILS/d' "$T/.state/workstreams/project/alpha/workstream.md" > "$T/a.tmp"
mv "$T/a.tmp" "$T/.state/workstreams/project/alpha/workstream.md"
# Restore the line: the checks below read alpha as healthy.
sed "s/^- \[ \] STANDING: the inbox stays empty -- FAILS $(date +%Y-%m-%d), HOLDS \(.*\)\$/- [ ] STANDING: the inbox stays empty -- HOLDS \1/" \
  "$T/.state/workstreams/project/alpha/workstream.md" > "$T/a.tmp"
mv "$T/a.tmp" "$T/.state/workstreams/project/alpha/workstream.md"
check "bare-anchor count (7) does not appear" \
  "! grep -q 'open tasks: 7' \"\$T/out.txt\""
check "gates counted" "grep -q 'open gates: 2' \"\$T/out.txt\""

echo "== A criterion that OPENS with a task ID is a criterion, not a task"
# The template mints criteria that name tasks; on 0.11.1 such a line was
# counted twice, as an open task and as an unmet criterion. Fired both
# ways: a criterion added must not move the task count, and a real task
# added must.
A="$T/.state/workstreams/project/alpha/workstream.md"
command cp "$A" "$T/alpha.bak"
printf -- '- [ ] #BD-1 in project/alpha (the first task) is checked off\n' >> "$A"
check "the planted criterion sits under Deletion Criteria" \
  "awk '/^## Deletion Criteria/ {f=1} f && /^- \\[ \\] #BD-1 in project/' \"\$A\" | grep -q ."
OUT_C=$(CLAUDE_PROJECT_DIR="$T" sh "$HOOK")
check "criterion opening with an ID: open tasks stays 5 and unmet criteria becomes 3" \
  "printf '%s\n' \"\$OUT_C\" | grep -q 'open tasks: 5, open gates: 2, unmet criteria: 3'"
check "the roster row agrees (5 open)" \
  "printf '%s\n' \"\$OUT_C\" | grep -E 'project/alpha +project' | grep -q ' 5 open'"
printf -- '- [ ] #G-BZ in project/alpha (a gate) is decided\n' >> "$A"
check "a criterion opening with a gate ID does not move the gate count" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'open tasks: 5, open gates: 2, unmet criteria: 4'"
ins_backlog "$A" "- [ ] #BD-7: a real task added"
check "a real task added to the Backlog moves the count to 6" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'open tasks: 6, open gates: 2'"
command mv "$T/alpha.bak" "$A"

echo "== A tracked executable that lost its mode bit is named"
# A permission-dropping copy leaves content untouched and mode 644; with
# the hooks registered through their interpreter the hook still runs, and
# says what lost the bit. Fired both ways: absent before the chmod.
printf '#!/bin/sh\necho tool\n' > "$T/tool.sh"; chmod +x "$T/tool.sh"
git add tool.sh && git commit -q -m "a tracked executable"
check "fixture: tool.sh is tracked as 100755" '[ "$(git ls-files -s tool.sh | cut -c1-6)" = "100755" ]'
check "no MODE line while the bit is set" "! CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q '^MODE:'"
chmod -x "$T/tool.sh"
check "MODE names the count and the file once the bit is lost" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q '^MODE: 1 tracked executable(s) are not executable on disk (first: tool.sh)'"
chmod +x "$T/tool.sh"

echo "== Dates derive from git, from the last ticked box or Decision change"
check "no false STALENESS from a 2020 updated: field" \
  "! grep -q '^STALENESS: no checkbox ticked or Decision changed' \"\$T/out.txt\""
check "no false ACTIVE.md lag from a 2020 updated: field" \
  "! grep -q 'ACTIVE.md last changed [0-9]*d before' \"\$T/out.txt\""
check "fixture: gamma's LAST commit is the reflow at NOW (sanity)" \
  "[ \"\$(git log -1 --format=%s -- .state/workstreams/maintain/gamma/workstream.md)\" = 'reflow gamma prose' ]"
check "genuinely old workstream IS flagged STALE despite the reflow commit (green side)" \
  "grep -q 'maintain/gamma.*STALE' \"\$T/out.txt\""
check "recently-committed workstream is NOT flagged STALE (red side)" \
  "! grep -q 'project/alpha.*STALE' \"\$T/out.txt\""
# An OPEN line minted at NOW is not activity: capture routes each
# finding to a Backlog line in its owner, and counting that line made a
# stale workstream read fresh with no work done.
ins_backlog "$T/.state/workstreams/maintain/gamma/workstream.md" "- [ ] #BD-3: fresh task"
commit_at "$NOW" 'gamma new open task'
check "a newly minted OPEN task at NOW leaves gamma STALE" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'maintain/gamma.*STALE'"
# Vary the input that must change the verdict: a box ticked at NOW.
sed 's/^- \[ \] #BD-3: fresh task$/- [x] #BD-3: fresh task/' \
  "$T/.state/workstreams/maintain/gamma/workstream.md" > "$T/g.tmp"
mv "$T/g.tmp" "$T/.state/workstreams/maintain/gamma/workstream.md"
commit_at "$NOW" 'gamma tick'
check "a box ticked at NOW clears STALE on gamma (the substantive test moves)" \
  "! CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'maintain/gamma.*STALE'"
# A workstream that never ticked a box or recorded a Decision ages from
# the commit that created it, whatever open lines were added since.
mk_ws "$T/.state/workstreams/explore/eta/workstream.md" explore active 1 0 0
grep -v '^- \[x\]' "$T/.state/workstreams/explore/eta/workstream.md" > "$T/e.tmp"
mv "$T/e.tmp" "$T/.state/workstreams/explore/eta/workstream.md"
commit_at "$OLD" 'create eta'
check "fixture: eta holds no ticked box and no Decision (sanity)" \
  "! grep -qE '^ *- \\[[xX]\\]|^### D[0-9]' \"\$T/.state/workstreams/explore/eta/workstream.md\""
ins_backlog "$T/.state/workstreams/explore/eta/workstream.md" "- [ ] #BD-4: minted later"
commit_at "$NOW" 'eta new open task'
check "a workstream with no tick or Decision ages from its creation commit, so it is STALE" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'explore/eta.*STALE'"
git rm -q -r "$T/.state/workstreams/explore/eta" && commit_at "$NOW" 'remove eta'

echo "== Paused rows: no STALE; NO-RESUME only where the pause names no trigger"
check "paused delta (100d, no resume trigger) is NOT flagged STALE" \
  "! grep -q 'feature/delta.*STALE' \"\$T/out.txt\""
check "fixture: delta says 'resuming' and 're-open' outside its Purpose (planted suppressor)" \
  "grep -q 'resuming a paused build' \"\$T/.state/workstreams/feature/delta/workstream.md\" && ! awk '/^## / && \$0 !~ /^## Purpose/ {exit} {print}' \"\$T/.state/workstreams/feature/delta/workstream.md\" | grep -qiE 'resum|re-?open'"
check "paused delta is flagged NO-RESUME despite the word in a Learning (green side)" \
  "grep -q 'feature/delta.*NO-RESUME' \"\$T/out.txt\""
check "fixture: epsilon names its resume trigger inside the Purpose (sanity)" \
  "awk '/^## / && \$0 !~ /^## Purpose/ {exit} {print}' \"\$T/.state/workstreams/feature/epsilon/workstream.md\" | grep -qi 'resume when'"
check "paused epsilon (100d, resume trigger named) carries no flag (red side)" \
  "grep -q 'feature/epsilon' \"\$T/out.txt\" && ! grep -q 'feature/epsilon.*\(STALE\|NO-RESUME\)' \"\$T/out.txt\""

echo "== Ghosts: a done frontmatter or a ledger line with the directory still present"
check "fixture: zeta's directory exists with status done (planted positive)" \
  "[ -f \"\$T/.state/workstreams/project/zeta/workstream.md\" ] && grep -q '^status: done' \"\$T/.state/workstreams/project/zeta/workstream.md\""
check "zeta (status done, directory present) is flagged GHOST" \
  "grep -q 'project/zeta.*GHOST' \"\$T/out.txt\""
check "beta (in the ledger, directory present) is flagged GHOST" \
  "grep -q 'project/beta.*GHOST' \"\$T/out.txt\""
check "alpha (active, not in the ledger) is NOT flagged GHOST (red side)" \
  "! grep -q 'project/alpha.*GHOST' \"\$T/out.txt\""
check "legend explains GHOST" "grep -q 'GHOST = ' \"\$T/out.txt\""

echo "== The roster reports every workstream, with its type"
check "roster header names all six" "grep -q 'Workstreams (6)' \"\$T/out.txt\""
check "unpointed workstream listed" "grep -q 'project/beta' \"\$T/out.txt\""
check "active pointer marked" "grep -q '^-> project/alpha' \"\$T/out.txt\""
check "oversized UNPOINTED workstream flagged SIZE" \
  "grep -q 'project/beta.*SIZE' \"\$T/out.txt\""
check "type and status surfaced per workstream" "grep -q 'maintain/gamma *maintain *active' \"\$T/out.txt\""
check "a paused row shows its type and status" "grep -q 'feature/delta *feature *paused' \"\$T/out.txt\""

echo "== GATE-READY reads the whole gate block for the DATED marker"
check "fixture: gamma's marker is on a continuation line, not the gate's first line" \
  "grep -q '^SATISFIED 2026-01-01' \"\$T/.state/workstreams/maintain/gamma/workstream.md\" && ! grep -q '#G-BX.*SATISFIED' \"\$T/.state/workstreams/maintain/gamma/workstream.md\""
check "GATE-READY on the row whose wrapped gate is recorded satisfied (green side)" \
  "grep -q 'maintain/gamma.*GATE-READY' \"\$T/out.txt\""
check "fixture: beta's gate line says satisfied in lower case only" \
  "grep -q '#G-BB.*satisfied' \"\$T/.state/workstreams/project/beta/workstream.md\" && ! grep -q '#G-BB.*SATISFIED' \"\$T/.state/workstreams/project/beta/workstream.md\""
check "no GATE-READY on the lower-case row (red side)" \
  "! grep -q 'project/beta.*GATE-READY' \"\$T/out.txt\""
check "fixture: beta carries a dated marker as the tail of a longer word" \
  "grep -q 'UNSATISFIED 2026-01-01' \"\$T/.state/workstreams/project/beta/workstream.md\""
check "no GATE-READY on the prefixed-word row (red side, the word boundary)" \
  "! grep -q 'project/beta.*GATE-READY' \"\$T/out.txt\""
check "fixture: alpha's gate carries the capitalised word with no date after it (planted mention)" \
  "grep -q 'the SATISFIED sentence quoted' \"\$T/.state/workstreams/project/alpha/workstream.md\""
check "no GATE-READY on the MENTION row (red side, the case that reached a release)" \
  "! grep -q 'project/alpha.*GATE-READY' \"\$T/out.txt\""
check "legend explains GATE-READY" "grep -q 'GATE-READY = ' \"\$T/out.txt\""

echo "== The inbox is named by its path"
touch "$T/.state/handoffs/from-elsewhere-20260101-000000.md"
check "handoff line names .state/handoffs/" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'Handoffs pending in .state/handoffs/: 1'"
rm -f "$T/.state/handoffs/from-elsewhere-20260101-000000.md"

echo "== An uncommitted arrival is named"
U="$T-inbox"
mkdir -p "$U/.state/handoffs" "$U/.state/workstreams"
git -C "$U" init -q -b main
H="$U/.state/handoffs"
printf -- '---\nfrom: elsewhere\n---\nfiled\n' > "$H/from-elsewhere-filed.md"
git -C "$U" add -- "$H/from-elsewhere-filed.md"
git -C "$U" -c commit.gpgsign=false -c user.name=t -c user.email=t@example.invalid commit -q -m filing -- "$H/from-elsewhere-filed.md"
check "a committed handoff alone draws no UNCOMMITTED line" \
  "! CLAUDE_PROJECT_DIR=\"\$U\" sh \"\$HOOK\" | grep -q 'UNCOMMITTED'"
printf -- '---\nfrom: elsewhere\n---\nloose\n' > "$H/from-elsewhere-loose.md"
check "an untracked handoff is named, the committed one is not" \
  "CLAUDE_PROJECT_DIR=\"\$U\" sh \"\$HOOK\" | grep 'UNCOMMITTED: 1 arrived without a filing commit' | grep 'from-elsewhere-loose.md' | grep -vq 'from-elsewhere-filed.md'"
check "the line says to commit each as a filing before triage" \
  "CLAUDE_PROJECT_DIR=\"\$U\" sh \"\$HOOK\" | grep -q 'commit each as a filing before triage'"
for n in 2 3 4; do printf -- 'x\n' > "$H/from-elsewhere-loose$n.md"; done
check "more than three are counted, three named and the rest summed" \
  "CLAUDE_PROJECT_DIR=\"\$U\" sh \"\$HOOK\" | grep -q 'UNCOMMITTED: 4 arrived without a filing commit (.* and 1 more)'"
rm -f "$H"/from-elsewhere-loose*.md
rm -rf "$U"

echo "== A handoff is aged by its frontmatter date, mtime only without one"
H="$T/.state/handoffs"
FILED=$(date -r "$((NOW - 30 * 86400))" +%Y-%m-%d 2>/dev/null || date -d "@$((NOW - 30 * 86400))" +%Y-%m-%d)
printf -- '---\nfrom: elsewhere\ndate: %s\nitems: 1\n---\nbody\n' "$FILED" > "$H/from-elsewhere-dated.md"
check "fixture: the dated handoff's mtime is today, as a stash pop leaves it" \
  "[ \$(( (NOW - \$(date -r \"\$H/from-elsewhere-dated.md\" +%s 2>/dev/null || stat -c %Y \"\$H/from-elsewhere-dated.md\")) / 86400 )) -eq 0 ]"
check "a dated handoff with a fresh mtime reports its filing age" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -qE 'Handoffs pending in .state/handoffs/: 1 \\(oldest: (29|30)d\\)'"
rm -f "$H/from-elsewhere-dated.md"
printf -- 'no frontmatter here\ndate: 2001-01-01\n' > "$H/from-elsewhere-undated.md"
touch -t "$(date -r "$((NOW - 10 * 86400))" +%Y%m%d%H%M 2>/dev/null || date -d "@$((NOW - 10 * 86400))" +%Y%m%d%H%M)" "$H/from-elsewhere-undated.md"
check "control: a handoff with no frontmatter date is aged by mtime, a body date ignored" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -qE 'Handoffs pending in .state/handoffs/: 1 \\(oldest: (9|10)d\\)'"
rm -f "$H/from-elsewhere-undated.md"

echo "== Day ages are whole days from the day's midnight, stable from run to run"
# BSD date -j took the unparsed time of day from the clock, so an age read
# n or n-1 by whether a second ticked between two clock reads. A date shim
# that sleeps a second before any `date -j` makes the tick certain: the
# old parse then reads one day short every time, the fixed one never.
DA="$T/dayage"
mkdir -p "$DA/.state/handoffs" "$DA/.state/workstreams/maintain/aged" "$T/slowbin"
DAY30=$(date -r "$((NOW - 30 * 86400))" +%Y-%m-%d 2>/dev/null || date -d "@$((NOW - 30 * 86400))" +%Y-%m-%d)
printf -- '---\nworkstream: maintain/aged\ntask: none\n---\n## Now\nx\n' > "$DA/.state/ACTIVE.md"
printf -- '---\nname: aged\ntype: maintain\nstatus: active\n---\n## Purpose\nA fixture.\n\n## Backlog\n### A (QA)\n- [ ] #QA-1: open\n\n## Deletion Criteria\n- [ ] STANDING: a condition -- HOLDS %s\n' "$DAY30" > "$DA/.state/workstreams/maintain/aged/workstream.md"
printf -- '---\nfrom: elsewhere\ndate: %s\nitems: 1\n---\nbody\n' "$DAY30" > "$DA/.state/handoffs/from-elsewhere.md"
REAL_DATE=$(command -v date)
printf '#!/bin/sh\ncase "$1" in -j) sleep 1 ;; esac\nexec %s "$@"\n' "$REAL_DATE" > "$T/slowbin/date"
chmod +x "$T/slowbin/date"
check "fixture: the shim is the date the hook finds first" "[ \"\$(PATH=\"\$T/slowbin:\$PATH\" command -v date)\" = \"\$T/slowbin/date\" ]"
check "a handoff dated 30 days ago reads 30d with a second passing mid-run, never 29d" \
  "PATH=\"\$T/slowbin:\$PATH\" CLAUDE_PROJECT_DIR=\"\$DA\" sh \"\$HOOK\" | grep -q 'Handoffs pending in .state/handoffs/: 1 (oldest: 30d)'"
check "a STANDING criterion re-checked 30 days ago reads 30d ago the same way" \
  "PATH=\"\$T/slowbin:\$PATH\" CLAUDE_PROJECT_DIR=\"\$DA\" sh \"\$HOOK\" | grep -q 'oldest re-check 30d ago'"

echo "== Installed kit version against the kit checkout's VERSION"
mkdir -p "$T/kit"
echo "0.10.1" > "$T/.claude/workstream-kit.version"
echo "0.10.2" > "$T/kit/VERSION"
check "behind: the line names both versions and the installer" \
  "WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'Kit: 0.10.1 installed, kit checkout has 0.10.2 -- upgrade with /workstream-upgrade (re-runs install.sh from the kit checkout'"
check "the gap line names the kit's own skill and install.sh, and no worktree" \
  "WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep '^Kit:' | grep -q 'install.sh' && ! WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep '^Kit:' | grep -q 'worktree'"
echo "0.10.1" > "$T/kit/VERSION"
check "equal: the line says it matches" \
  "WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'Kit: 0.10.1 installed, matches the kit checkout'"
# Same VERSION, but the checkout carries commits past the installed source:
# the kit's own steward sees this at every session start of a build, and
# "matches" there is false. The source stamp names the installed commit.
git -C "$T/kit" init -q
git -C "$T/kit" config commit.gpgsign false
git -C "$T/kit" config user.name fixture
git -C "$T/kit" config user.email fixture@example.invalid
git -C "$T/kit" add VERSION && git -C "$T/kit" commit -q -m 'release'
KIT_SRC=$(git -C "$T/kit" rev-parse --short HEAD)
echo later > "$T/kit/later" && git -C "$T/kit" add later && git -C "$T/kit" commit -q -m 'unreleased'
printf 'version: 0.10.1\nsource: %s\nref: v0.10.1\n' "$KIT_SRC" > "$T/.claude/workstream-kit.source"
check "ahead at the same VERSION: names the source and the commit count, says unreleased" \
  "WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'Kit: 0.10.1 installed from $KIT_SRC; the kit checkout is 1 commit(s) past it at the same VERSION -- an unreleased build'"
check "ahead at the same VERSION: does NOT say matches (red side)" \
  "! WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'matches the kit checkout'"
printf 'version: 0.10.1\nsource: %s\nref: v0.10.1\n' "$(git -C "$T/kit" rev-parse --short HEAD)" > "$T/.claude/workstream-kit.source"
check "source at the checkout HEAD: matches again" \
  "WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'Kit: 0.10.1 installed, matches the kit checkout'"
# A source commit ABSENT from the checkout's history (a re-cut dropped it,
# or the stamp came from another checkout): neither "matches" nor "an
# unreleased build" -- the project is the one behind.
printf 'version: 0.10.1\nsource: 0123abc\nref: v0.10.1\n' > "$T/.claude/workstream-kit.source"
check "a source commit that does not exist in the checkout: not in history, re-install" \
  "WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'Kit: 0.10.1 installed from 0123abc, which is not in this kit checkout.s history'"
# The same with a commit that EXISTS but is not an ancestor of the tip
# (the re-cut case: the old release commit survives at a backup tag).
KIT_BRANCH=$(git -C "$T/kit" rev-parse --abbrev-ref HEAD)
git -C "$T/kit" checkout -q --detach && git -C "$T/kit" commit -q --allow-empty -m 'old release, kept only at a tag'
KIT_OLD=$(git -C "$T/kit" rev-parse --short HEAD)
git -C "$T/kit" -c tag.gpgsign=false tag -a -m old backup/old "$KIT_OLD" && git -C "$T/kit" checkout -q "$KIT_BRANCH"
printf 'version: 0.10.1\nsource: %s\nref: v0.10.1\n' "$KIT_OLD" > "$T/.claude/workstream-kit.source"
check "a source commit reachable only through a tag, not an ancestor of the tip: not in history, never 'unreleased build' or 'matches'" \
  "WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep '^Kit:' | grep -q 'not in this kit checkout.s history' && ! WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep '^Kit:' | grep -q -e 'unreleased' -e 'matches'"
printf 'version: 0.10.1\nsource: %s\nref: v0.10.1\n' "$(git -C "$T/kit" rev-parse --short HEAD)" > "$T/.claude/workstream-kit.source"
# The CHECKOUT behind the project: a project upgraded on one machine,
# pulled on another whose kit checkout was not. Read as an upgrade, the
# advice was an install that downgrades.
git -C "$T/kit" checkout -q "$KIT_BRANCH"
echo "0.10.2" > "$T/kit/VERSION" && git -C "$T/kit" add VERSION && git -C "$T/kit" commit -q -m 'newer release'
KIT_NEWER=$(git -C "$T/kit" rev-parse --short HEAD)
echo "0.10.2" > "$T/.claude/workstream-kit.version"
printf 'version: 0.10.2\nsource: %s\nref: v0.10.2\n' "$KIT_NEWER" > "$T/.claude/workstream-kit.source"
git -C "$T/kit" checkout -q --detach HEAD~1
check "fixture: the checkout is at 0.10.1, one commit behind the installed source" \
  "[ \"\$(cat \"\$T/kit/VERSION\")\" = 0.10.1 ] && git -C \"\$T/kit\" merge-base --is-ancestor HEAD \"$KIT_NEWER\""
check "a checkout behind the installed source (by ancestry): says BEHIND and to pull, never to upgrade" \
  "WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep '^Kit:' | grep -q 'kit checkout is BEHIND it (has 0.10.1, installed source $KIT_NEWER) -- pull the kit checkout' && ! WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep '^Kit:' | grep -q 'upgrade with'"
# The installed source unknown to this checkout (never fetched): the
# versions decide, compared as numbers -- 0.10.10 is after 0.10.9, which
# a string comparison gets backwards.
printf 'version: 0.10.10\nsource: 0123abc\nref: v0.10.10\n' > "$T/.claude/workstream-kit.source"
echo "0.10.10" > "$T/.claude/workstream-kit.version"
echo "0.10.9" > "$T/kit/VERSION"
check "a source this checkout lacks, installed 0.10.10 against a checkout at 0.10.9: BEHIND" \
  "WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep '^Kit:' | grep -q 'Kit: 0.10.10 installed, but the kit checkout is BEHIND it (has 0.10.9'"
echo "0.10.9" > "$T/.claude/workstream-kit.version"
echo "0.10.10" > "$T/kit/VERSION"
check "control: installed 0.10.9 against a checkout at 0.10.10: upgrade, not BEHIND" \
  "WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep '^Kit:' | grep -q 'Kit: 0.10.9 installed, kit checkout has 0.10.10 -- upgrade' && ! WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q 'BEHIND'"
git -C "$T/kit" checkout -q -- VERSION
git -C "$T/kit" checkout -q "$KIT_BRANCH"
echo "0.10.1" > "$T/.claude/workstream-kit.version"
rm -f "$T/.claude/workstream-kit.source"
check "WORKSTREAM_KIT_DIR names no checkout: silent, no Kit line (degrades rather than guesses)" \
  "! WORKSTREAM_KIT_DIR=\"\$T/nokit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q '^Kit:'"
# A checkout in the fleet's worktree layout under HOME, with the variable
# unset: the hook must not find it -- the layout is a private convention
# the hook no longer carries.
mkdir -p "$T/home/Workspace/WORKTREES/GITHUB/someone/claude-workstream-kit/main"
echo "0.10.1" > "$T/home/Workspace/WORKTREES/GITHUB/someone/claude-workstream-kit/main/VERSION"
check "WORKSTREAM_KIT_DIR unset: silent even with a checkout in the old guessed layout under HOME" \
  "! WORKSTREAM_KIT_DIR= HOME=\"\$T/home\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q '^Kit:'"
rm -f "$T/.claude/workstream-kit.version"
check "no installed stamp: no Kit line" \
  "! WORKSTREAM_KIT_DIR=\"\$T/kit\" CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q '^Kit:'"

echo "== Which checkout was read, and worktrees holding newer state"
# A resumed session can work in a worktree while the hook reads the launch
# directory; nothing the hook is given names the worktree. It names the
# checkout it read and lists other worktrees with .state/ commits this one
# lacks.
check "a repository with one worktree: no checkout line" \
  "! CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -q -e '^Checkout read:' -e 'NEWER STATE'"
WM="$T/wtmain"
mkdir -p "$WM/.state"
WM=$(CDPATH= cd -- "$WM" && pwd)
printf -- '---\nworkstream: none\ntask: none\n---\n## Now\nmain\n' > "$WM/.state/ACTIVE.md"
git -C "$WM" init -q
git -C "$WM" config commit.gpgsign false
git -C "$WM" config user.name fixture
git -C "$WM" config user.email fixture@example.invalid
git -C "$WM" add -A && git -C "$WM" commit -q -m init
git -C "$WM" worktree add -q "$T/wtside" -b side
printf -- '---\nworkstream: none\ntask: none\n---\n## Now\nside, further on\n' > "$T/wtside/.state/ACTIVE.md"
git -C "$T/wtside" add -A && git -C "$T/wtside" commit -q -m 'state moves on the side branch'
echo code > "$T/wtside/code.txt" && git -C "$T/wtside" add -A && git -C "$T/wtside" commit -q -m 'a code commit'
check "from the main checkout: names the checkout read and the worktree with one .state commit it lacks" \
  "CLAUDE_PROJECT_DIR=\"\$WM\" sh \"\$HOOK\" | grep -q \"^Checkout read: \$WM (\" && CLAUDE_PROJECT_DIR=\"\$WM\" sh \"\$HOOK\" | grep -q 'NEWER STATE: .*/wtside (side) has 1 commit(s) changing .state/ that this checkout lacks'"
check "the checkout line comes before ACTIVE.md, so it is read first" \
  "[ \"\$(CLAUDE_PROJECT_DIR=\"\$WM\" sh \"\$HOOK\" | grep -n -e '^Checkout read:' -e '^## Now' | head -1 | cut -d: -f2)\" = 'Checkout read' ]"
check "from the worktree, ahead of main: the checkout line, and no NEWER STATE (main lacks nothing it has)" \
  "CLAUDE_PROJECT_DIR=\"\$T/wtside\" sh \"\$HOOK\" | grep -q '^Checkout read: .*/wtside (side), one of 2 worktrees' && ! CLAUDE_PROJECT_DIR=\"\$T/wtside\" sh \"\$HOOK\" | grep -q 'NEWER STATE'"
git -C "$T/wtside" reset -q --hard HEAD~2 && echo more > "$T/wtside/code.txt" && git -C "$T/wtside" add -A && git -C "$T/wtside" commit -q -m 'code only'
check "control: a worktree ahead only in code, not in .state/: no NEWER STATE line" \
  "CLAUDE_PROJECT_DIR=\"\$WM\" sh \"\$HOOK\" | grep -q '^Checkout read:' && ! CLAUDE_PROJECT_DIR=\"\$WM\" sh \"\$HOOK\" | grep -q 'NEWER STATE'"

echo "== The drain trigger: fires when python3 is on the path, silent otherwise"
# beta is oversized and delta has an undispositioned Learning; alpha's two
# STANDING lines are both stamped today by now, so it is quiet, as is gamma.
OUT3=$(CLAUDE_PROJECT_DIR="$T" sh "$HOOK")
printf '%s\n' "$OUT3" > "$T/out3.txt"
check "fixture: python3 is on the path" "command -v python3 >/dev/null"
check "the Drain header names the sub-command and the skill" "grep -q '^Drain (workstream-record.py fires -- run /workstream-extract' \"\$T/out3.txt\""
check "beta fires on size and delta on the undispositioned Learning" \
  "grep -q '^  project/beta: fires -- size 68KB past 64KB' \"\$T/out3.txt\" && grep -q '^  feature/delta: fires -- undispositioned Learnings 1' \"\$T/out3.txt\""
check "alpha (both STANDING lines stamped today) and gamma are quiet and print no Drain line" \
  "! grep -q '^  project/alpha' \"\$T/out3.txt\" && ! grep -q '^  maintain/gamma' \"\$T/out3.txt\""
check "exactly two workstreams fire" "[ \"\$(grep -c ': fires -- ' \"\$T/out3.txt\")\" = 2 ]"
check "the SIZE line and the roster still print (the floor stays)" "grep -q '^SIZE:\\|SIZE' \"\$T/out3.txt\" && grep -q 'Workstreams (6)' \"\$T/out3.txt\""
# Hide python3: a PATH holding every tool the hook uses and no python.
mkdir -p "$T/bin"
for tool in sh git date awk grep sed wc head cut tr basename dirname sort cat stat tail ls; do
  p=$(command -v "$tool" 2>/dev/null) && ln -s "$p" "$T/bin/$tool" 2>/dev/null || true
done
check "fixture: the restricted PATH has no python3" "! PATH=\"\$T/bin\" command -v python3 >/dev/null 2>&1"
OUT4=$(PATH="$T/bin" CLAUDE_PROJECT_DIR="$T" sh "$HOOK")
printf '%s\n' "$OUT4" > "$T/out4.txt"
check "without python3 no Drain block prints" "! grep -q '^Drain' \"\$T/out4.txt\" && ! grep -q ': fires -- ' \"\$T/out4.txt\""
grep -v '^Drain\|^  [a-z]*/[a-z]*: fires -- ' "$T/out3.txt" > "$T/out3-minus.txt"
check "everything else is identical to the python3 run (the roster, SIZE, the flags)" "cmp -s \"\$T/out3-minus.txt\" \"\$T/out4.txt\""

echo "== The roster survives an unpointed project"
sed 's|^workstream: project/alpha|workstream: none|' "$T/.state/ACTIVE.md" > "$T/a.tmp"
mv "$T/a.tmp" "$T/.state/ACTIVE.md"
OUT2=$(CLAUDE_PROJECT_DIR="$T" sh "$HOOK")
printf '%s\n' "$OUT2" > "$T/out2.txt"
check "roster still prints with pointer none" "grep -q 'Workstreams (6)' \"\$T/out2.txt\""
check "SIZE still reaches an unpointed workstream" "grep -q 'project/beta.*SIZE' \"\$T/out2.txt\""
check "no active-detail line when unpointed" "! grep -q 'Active workstream:' \"\$T/out2.txt\""
check "hook exits 0 when unpointed" "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" >/dev/null"

echo "== Uncommitted tracked files, and the commit-count lag"
# A fixture of its own, so the main one's state does not decide the case.
U="$T/dirty"
mkdir -p "$U/.state/workstreams/project/one"
(
  cd "$U"
  git init -q -b main
  git config user.name "kit tests"; git config user.email "tests@example.invalid"
  git config commit.gpgsign false
)
mk_ws "$U/.state/workstreams/project/one/workstream.md" project active 1 0 0
printf -- '---\nworkstream: project/one\ntask: none\n---\n## Now\nFixture.\n' > "$U/.state/ACTIVE.md"
i=1; while [ "$i" -le 6 ]; do echo "file $i" > "$U/f$i.txt"; i=$((i + 1)); done
( cd "$U" && commit_at "$NOW" 'fixture' )
OUTU=$(CLAUDE_PROJECT_DIR="$U" sh "$HOOK")
check "a clean tree prints no UNCOMMITTED line" "! printf '%s\n' \"\$OUTU\" | grep -q '^UNCOMMITTED:'"
echo new > "$U/untracked.txt"
OUTU=$(CLAUDE_PROJECT_DIR="$U" sh "$HOOK")
check "an untracked file alone prints no UNCOMMITTED line" "! printf '%s\n' \"\$OUTU\" | grep -q '^UNCOMMITTED:'"
echo edit >> "$U/f1.txt"
echo edit >> "$U/.state/workstreams/project/one/workstream.md"
OUTU=$(CLAUDE_PROJECT_DIR="$U" sh "$HOOK")
check "tracked edits print one line naming the state file first" \
  "printf '%s\n' \"\$OUTU\" | grep -q '^UNCOMMITTED: 2 tracked file(s) changed and not committed: .state/workstreams/project/one/workstream.md, f1.txt\\.'"
i=2; while [ "$i" -le 6 ]; do echo edit >> "$U/f$i.txt"; i=$((i + 1)); done
OUTU=$(CLAUDE_PROJECT_DIR="$U" sh "$HOOK")
check "past five names the line counts the rest" \
  "printf '%s\n' \"\$OUTU\" | grep -q '^UNCOMMITTED: 7 tracked file(s) .*, f4.txt and 2 more\\.'"
check "the UNCOMMITTED line is one line" "[ \"\$(printf '%s\n' \"\$OUTU\" | grep -c '^UNCOMMITTED:')\" = 1 ]"
( cd "$U" && git checkout -q -- . && rm -f untracked.txt )
echo "- note one" >> "$U/.state/workstreams/project/one/workstream.md"
( cd "$U" && commit_at "$NOW" 'one workstream change' )
OUTU=$(CLAUDE_PROJECT_DIR="$U" sh "$HOOK")
check "one workstream commit past ACTIVE.md prints no lag line" "! printf '%s\n' \"\$OUTU\" | grep -q 'commits changed workstream files'"
echo "- note two" >> "$U/.state/workstreams/project/one/workstream.md"
( cd "$U" && commit_at "$NOW" 'a second workstream change' )
echo "other" >> "$U/f1.txt"
( cd "$U" && commit_at "$NOW" 'a change outside the workstreams' )
OUTU=$(CLAUDE_PROJECT_DIR="$U" sh "$HOOK")
check "two workstream commits past ACTIVE.md print the lag line, counting only those" \
  "printf '%s\n' \"\$OUTU\" | grep -q '^STALENESS: 2 commits changed workstream files since ACTIVE.md last changed'"
echo "Fixture again." >> "$U/.state/ACTIVE.md"
( cd "$U" && commit_at "$NOW" 'pointer updated' )
OUTU=$(CLAUDE_PROJECT_DIR="$U" sh "$HOOK")
check "an ACTIVE.md commit resets the count" "! printf '%s\n' \"\$OUTU\" | grep -q 'commits changed workstream files'"

echo "== The resume target leads, and an oversized print says so first"
# A print past the harness's inline point is replaced by a preview of its
# opening lines, so the pointer and Next must come first and the flag
# must sit ahead of everything.
TMPD="$U/hooktmp"; mkdir -p "$TMPD"
printf -- '---\nworkstream: project/one\ntask: none\n---\n## Now\nNOW-TEXT here.\n\n## Next\nNEXT-TEXT here.\n\n## Blockers\nBLOCKERS-TEXT here.\n' > "$U/.state/ACTIVE.md"
OUTU=$(TMPDIR="$TMPD" CLAUDE_PROJECT_DIR="$U" sh "$HOOK")
check "a small print has no OUTPUT line and opens on the roster header" \
  "! printf '%s\n' \"\$OUTU\" | grep -q '^OUTPUT:' && [ \"\$(printf '%s\n' \"\$OUTU\" | head -1)\" = '--- Workstreams ---' ]"
check "ACTIVE.md's Next prints before its Now, and Blockers after both" \
  "[ \"\$(printf '%s\n' \"\$OUTU\" | grep -n 'NEXT-TEXT' | cut -d: -f1)\" -lt \"\$(printf '%s\n' \"\$OUTU\" | grep -n 'NOW-TEXT' | cut -d: -f1)\" ] && [ \"\$(printf '%s\n' \"\$OUTU\" | grep -n 'NOW-TEXT' | cut -d: -f1)\" -lt \"\$(printf '%s\n' \"\$OUTU\" | grep -n 'BLOCKERS-TEXT' | cut -d: -f1)\" ]"
check "the frontmatter still prints first, the pointer ahead of Next" \
  "[ \"\$(printf '%s\n' \"\$OUTU\" | grep -n '^workstream: project/one' | cut -d: -f1)\" -lt \"\$(printf '%s\n' \"\$OUTU\" | grep -n 'NEXT-TEXT' | cut -d: -f1)\" ]"
i=1; while [ "$i" -le 200 ]; do echo "BLOCKERS-TEXT padding line $i, long enough to push the print past its inline point." >> "$U/.state/ACTIVE.md"; i=$((i + 1)); done
OUTU=$(TMPDIR="$TMPD" CLAUDE_PROJECT_DIR="$U" sh "$HOOK")
check "an oversized print opens with the OUTPUT line, naming its size" \
  "printf '%s\n' \"\$OUTU\" | head -1 | grep -q '^OUTPUT: this print is [0-9]*KB, past the 10240-byte point'"
check "and the Next text is inside its first 2,000 bytes" "printf '%s\n' \"\$OUTU\" | head -c 2000 | grep -q 'NEXT-TEXT'"
check "the hook leaves no temporary file behind" "[ -z \"\$(ls -A \"\$TMPD\")\" ]"

echo "== A template comment in the Purpose does not count as a resume trigger"
P="$T/pcomment"
mkdir -p "$P/.state/workstreams/feature/kept" "$P/.state/workstreams/feature/named"
(
  cd "$P"
  git init -q -b main
  git config user.name "kit tests"; git config user.email "tests@example.invalid"
  git config commit.gpgsign false
)
KEPT="$P/.state/workstreams/feature/kept/workstream.md"
NAMED="$P/.state/workstreams/feature/named/workstream.md"
# Both keep the create template's guidance comment; only named adds its own trigger.
add_template_comment() {
  mk_ws "$1" feature paused 1 0 0
  sed 's/^a reflow may rewrap without changing any task\.$/&\
<!-- A paused workstream says here what resumes it; the hook'"'"'s NO-RESUME flag reads only the frontmatter and this section. -->/' \
    "$1" > "$P/w.tmp" && mv "$P/w.tmp" "$1"
}
add_template_comment "$KEPT"
add_template_comment "$NAMED"
sed 's/^a reflow may rewrap without changing any task\.$/& Resume when the vendor ships./' \
  "$P/.state/workstreams/feature/named/workstream.md" > "$P/w.tmp" && mv "$P/w.tmp" "$P/.state/workstreams/feature/named/workstream.md"
printf -- '---\nworkstream: none\ntask: none\n---\n' > "$P/.state/ACTIVE.md"
( cd "$P" && commit_at "$OLDER" 'paused long ago' )
OUTP=$(CLAUDE_PROJECT_DIR="$P" sh "$HOOK")
check "fixture: the kept workstream's only resume word is inside the comment" \
  "grep -c 'resum' \"\$P/.state/workstreams/feature/kept/workstream.md\" | grep -qx 1 && grep -q '<!--.*resumes it' \"\$P/.state/workstreams/feature/kept/workstream.md\""
check "a paused workstream whose Purpose holds only the template comment is flagged NO-RESUME" \
  "printf '%s\n' \"\$OUTP\" | grep -q 'feature/kept.*NO-RESUME'"
check "control: the same comment beside a named trigger is not flagged" \
  "printf '%s\n' \"\$OUTP\" | grep -q 'feature/named' && ! printf '%s\n' \"\$OUTP\" | grep -q 'feature/named.*NO-RESUME'"

echo "== A STANDING criterion not yet established is reported apart, pointing at the backlog"
N="$T/unest"
mkdir -p "$N/.state/workstreams/maintain/m"
(cd "$N" && git init -q -b main && git config user.name t && git config user.email t@example.invalid && git config commit.gpgsign false)
mk_ws "$N/.state/workstreams/maintain/m/workstream.md" maintain active 1 0 0
TODAY=$(date +%Y-%m-%d)
printf -- '- [ ] STANDING: the inbox stays empty -- HOLDS %s\n- [ ] STANDING: the mirror is fresh -- UNESTABLISHED %s\n' "$TODAY" "$TODAY" >> "$N/.state/workstreams/maintain/m/workstream.md"
printf -- '---\nworkstream: maintain/m\ntask: none\n---\n' > "$N/.state/ACTIVE.md"
( cd "$N" && commit_at "$NOW" 'fixture' )
check "one held and one not yet established: the age, then the count apart" \
  "CLAUDE_PROJECT_DIR=\"\$N\" sh \"\$HOOK\" | grep -q 'standing: 2 (oldest re-check 0d ago, 1 not yet established, which the backlog makes true)'"
sed "s/HOLDS $TODAY\$/UNESTABLISHED $TODAY/" "$N/.state/workstreams/maintain/m/workstream.md" > "$N/w.tmp" && mv "$N/w.tmp" "$N/.state/workstreams/maintain/m/workstream.md"
check "both not yet established: no age is invented" \
  "CLAUDE_PROJECT_DIR=\"\$N\" sh \"\$HOOK\" | grep -q 'standing: 2 (2 not yet established, which the backlog makes true)'"
sed "s/the mirror is fresh -- UNESTABLISHED $TODAY\$/the mirror is fresh -- UNESTABLISHED 2020-01-01, HOLDS $TODAY/" "$N/.state/workstreams/maintain/m/workstream.md" > "$N/w.tmp" && mv "$N/w.tmp" "$N/.state/workstreams/maintain/m/workstream.md"
check "control: a newer HOLDS makes it an ordinary held criterion" \
  "CLAUDE_PROJECT_DIR=\"\$N\" sh \"\$HOOK\" | grep -q 'standing: 2 (oldest re-check 0d ago, 1 not yet established, which the backlog makes true)'"

echo "== Degenerate inputs"
rm -rf "$T/.state/workstreams"
check "no workstreams: exits 0, prints no roster" \
  "CLAUDE_PROJECT_DIR=\"\$T\" sh \"\$HOOK\" | grep -qv 'Workstreams ('"
check "missing .state: exits 0 silently" \
  "[ -z \"\$(CLAUDE_PROJECT_DIR=\"\$T/nope\" sh \"\$HOOK\")\" ]"

echo
if [ "$RESULT" -eq 0 ]; then
  echo "SESSION-START ACCEPTANCE: ALL CHECKS PASS"
else
  echo "SESSION-START ACCEPTANCE: FAILURES ABOVE"
fi
exit "$RESULT"
