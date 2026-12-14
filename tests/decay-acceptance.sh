#!/bin/sh
# Offline acceptance test for `workstream-record.py decay`: the
# critical-path decay compare, on commit TIMESTAMPS. Builds a git
# fixture with GIT_COMMITTER_DATE controlled: a task minted the same
# day but hours after the paragraph is reported; a task minted before
# it is not; a workstream with no paragraph reports not found; a task
# re-worded after minting keeps its mint timestamp; an uncommitted
# workstream.md is unmeasurable rather than current; a gate is not a
# task. Plus the non-conforming fixture (wrapped open line, indented
# sub-task, suffixed heading) and the paragraph lifted from the corpus.
set -eu

KIT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
SCRIPT="$KIT_DIR/.claude/scripts/workstream-record.py"
T=$(mktemp -d "${TMPDIR:-/tmp}/ws-decay-test.XXXXXX")
RESULT=0
trap 'rm -rf "$T"' EXIT

check() { if eval "$2"; then echo "PASS: $1"; else echo "FAIL: $1"; RESULT=1; fi; }

DAY=1767225600   # 2026-01-01T00:00:00Z
commit_at() { # <epoch> <message>
  git add -A
  GIT_COMMITTER_DATE="@$1 +0000" GIT_AUTHOR_DATE="@$1 +0000" git commit -q -m "$2"
}

cd "$T"
git init -q -b main
git config user.email fixture@example.invalid
git config user.name Fixture
git config commit.gpgsign false
mkdir -p .state/workstreams/maintain/kit .state/workstreams/feature/plain
W=.state/workstreams/maintain/kit/workstream.md

# Commit 1 (00:00): the paragraph, one task minted before it (#QG-1),
# and the gate. The paragraph is lifted 2026-09-05 from
# maintain/claude-workstream-kit in the project that built this
# sub-command.
cat > "$W" <<'FIX'
---
name: kit
type: maintain
status: active
---
## Backlog
**Critical path.** Order only, by design (D80): status and
measurements live on the #G-QG gate line, which every gate updates.
QG evaluations queue, #QG-1 first -> #G-QG (each item decided or
deferred) -> build of the approved items -> release -> AD re-install
of the consumers -> the next queue.

### Observed Kit Gaps (QG) -- the heading carries a suffix, as real files do
- [ ] #QG-1: the first evaluation, minted with the paragraph
- [ ] #G-QG: USER CHECKPOINT -- approve any kit change
FIX
# queue: the same paragraph with NO task named (the order-only shape,
# D80 in the workstream it was lifted from): a task minted after it is
# what the paragraph predicts, so it is reported as a count, not a list.
mkdir -p .state/workstreams/maintain/queue
Q=.state/workstreams/maintain/queue/workstream.md
cat > "$Q" <<'FIX'
---
name: queue
type: maintain
status: active
---
## Backlog
**Critical path.** Order only, by design: QG evaluations queue ->
#G-QG (each item decided or deferred) -> build -> release -> the
next queue.

### Observed Kit Gaps (QG)
- [ ] #QG-1: the first evaluation, minted with the paragraph
- [ ] #G-QG: USER CHECKPOINT -- approve any kit change
FIX
cat > .state/workstreams/feature/plain/workstream.md <<'FIX'
---
name: plain
type: feature
status: active
---
## Backlog
- [ ] #PL-1: a task in a workstream with no critical path
FIX
commit_at "$DAY" "paragraph and QG-1"

# Commit 2 (03:00, same day): the paragraph's last line is edited, so its
# newest timestamp moves to 03:00.
sed -i.bak 's/consumers -> the next queue\./consumers -> the next queue, then triage./' "$W" && rm -f "$W.bak"
commit_at "$((DAY + 3 * 3600))" "edit the paragraph"

# Commit 3 (05:00, same day): #QG-2 minted, wrapped against the
# convention, with an indented sub-task #QG-2a.
cat >> "$W" <<'FIX'
- [ ] #QG-2: the second evaluation, minted two hours after the
paragraph's last edit, wrapped against the convention
  - [ ] #QG-2a: an indented sub-task minted with it
FIX
printf -- '- [ ] #QG-2: minted after the order-only paragraph\n' >> "$Q"
commit_at "$((DAY + 5 * 3600))" "mint QG-2"

# Commit 4 (next day): #QG-1 re-worded; its mint stays at commit 1.
sed -i.bak 's/the first evaluation, minted with the paragraph/the first evaluation, re-worded a day later/' "$W" && rm -f "$W.bak"
commit_at "$((DAY + 86400))" "reword QG-1"

python3 "$SCRIPT" decay "$T" > "$T/out.json"
q() { jq -r ".workstreams[] | select(.path | endswith(\"kit/workstream.md\")) | $1" "$T/out.json"; }

echo "== Sanity"
check "four commits, the paragraph's last line changed at +3h" \
  "[ \"\$(git rev-list --count HEAD)\" = 4 ] && [ \"\$(git log -1 --format=%ct -- $W)\" = $((DAY + 86400)) ]"
check "#QG-2 sits on a wrapped line and #QG-2a is indented" "grep -q '^paragraph.s last edit' $W && grep -q '^  - \\[ \\] #QG-2a' $W"

echo "== The compare"
check "the paragraph's newest commit time is +3h (the edit), not +0" '[ "$(q ".critical_path.newest_commit_time")" = "'$((DAY + 3 * 3600))'" ]'
check "the paragraph names a task, so its shape is named and minted_since counts the two" '[ "$(q ".shape")" = "named" ] && [ "$(q ".minted_since")" = "2" ]'
qq() { jq -r ".workstreams[] | select(.path | endswith(\"queue/workstream.md\")) | $1" "$T/out.json"; }
check "queue: a paragraph naming no task (the gate aside) is queue-shaped, reports minted_since 1 and lists no task" \
  '[ "$(qq ".shape")" = "queue" ] && [ "$(qq ".minted_since")" = "1" ] && [ "$(qq ".minted_after | length")" = "0" ] && [ "$(qq ".open_tasks")" = "2" ]'
check "the paragraph spans 5 lines from its first" '[ "$(q ".critical_path.lines")" = "5" ]'
check "#QG-2 (minted +5h, two hours after the edit) is reported with after_by_seconds 7200" \
  '[ "$(q ".minted_after[] | select(.id == \"#QG-2\") | .after_by_seconds")" = "7200" ]'
check "#QG-2a (the indented sub-task) is reported too" '[ "$(q ".minted_after[] | select(.id == \"#QG-2a\") | .id")" = "#QG-2a" ]'
check "#QG-1 (minted before the edit, re-worded after it) is NOT reported: rewording keeps the mint" \
  '[ "$(q "[.minted_after[] | select(.id == \"#QG-1\")] | length")" = "0" ]'
check "the gate #G-QG is not a task and is not reported" '[ "$(q "[.minted_after[] | select(.id == \"#G-QG\")] | length")" = "0" ]'
check "open_tasks counts the three tasks, not the gate" '[ "$(q ".open_tasks")" = "3" ]'
check "the workstream with no paragraph still counts its open task (open_tasks 1)" \
  '[ "$(jq -r ".workstreams[] | select(.path | endswith(\"plain/workstream.md\")) | .open_tasks" "$T/out.json")" = "1" ]'
check "the workstream with no paragraph reports not found" \
  '[ "$(jq -r ".workstreams[] | select(.path | endswith(\"plain/workstream.md\")) | .critical_path" "$T/out.json")" = "not found" ]'

echo "== Vary one input: an uncommitted edit makes the file unmeasurable, not current"
printf -- '- [ ] #QG-3: an uncommitted task\n' >> "$W"
python3 "$SCRIPT" decay "$T" > "$T/out2.json"
check "unmeasurable names the file and minted_after is empty" \
  '[ "$(jq -r ".workstreams[] | select(.path | endswith(\"kit/workstream.md\")) | .unmeasurable" "$T/out2.json")" = "uncommitted changes in $W" ] && [ "$(jq -r ".workstreams[] | select(.path | endswith(\"kit/workstream.md\")) | .minted_after | length" "$T/out2.json")" = "0" ]'
# `null | length` is 0 in jq, so the check above passes on a 0 and on a
# null alike; these read the raw value. A field that could not be measured
# is null, never the 0 or [] that a measured answer could also be.
k2() { jq -c ".workstreams[] | select(.path | endswith(\"kit/workstream.md\")) | $1" "$T/out2.json"; }
check "unmeasurable: minted_since is null, not a measured-looking 0" '[ "$(k2 ".minted_since")" = "null" ]'
check "unmeasurable: minted_after is null, not an empty list" '[ "$(k2 ".minted_after")" = "null" ]'
check "unmeasurable: the open count is still the file's (four tasks)" '[ "$(k2 ".open_tasks")" = "4" ]'
check "queue: minted_after is null, since a queue lists no task" '[ "$(qq ".minted_after")" = "null" ]'
check "no paragraph: minted_since is null, since there is nothing to compare against" \
  '[ "$(jq -c ".workstreams[] | select(.path | endswith(\"plain/workstream.md\")) | .minted_since" "$T/out.json")" = "null" ]'
git checkout -q -- "$W"
check "after reverting, the measure is back (#QG-2 reported again, minted_since 2)" \
  '[ "$(python3 "$SCRIPT" decay "$T" | jq -r ".workstreams[] | select(.path | endswith(\"kit/workstream.md\")) | \"\(.minted_after | length) \(.minted_since)\"")" = "2 2" ]'

echo "== An edit to the paragraph re-baselines the compare, and is reported"
# On 0.11.5 any edit to a named critical path made every task minted
# before it stop counting, and a commit that minted a task while touching
# the paragraph counted none: a review that edited the path read the next
# run's zero as a path followed. The re-baseline is now reported.
mkdir -p "$T/rb" && cd "$T/rb"
git init -q -b main && git config user.email fixture@example.invalid && git config user.name Fixture && git config commit.gpgsign false
mkdir -p .state/workstreams/feature/rebase
RW=.state/workstreams/feature/rebase/workstream.md
rbfile() { # <path word> <extra tasks>
  printf -- '---\nname: rebase\ntype: feature\nstatus: active\n---\n## Purpose\nA fixture.\n\n**Critical path.** #PL-1 leads, %s.\n\n## Backlog\n### Plan (PL)\n- [ ] #PL-1: the named task\n- [ ] #PL-2: an unnamed task from the start\n%b' "$1" "$2" > "$RW"
}
rbfile "then the rest" ""
commit_at "$DAY" "the path"
rbfile "then the rest" '- [ ] #PL-3: minted after the path\n'
commit_at "$((DAY + 100))" "a task after the path"
rbq() { python3 "$SCRIPT" decay "$T/rb" | jq -r ".workstreams[0] | $1"; }
check "before the edit: one task minted after the path" '[ "$(rbq ".minted_since")" = "1" ] && [ "$(rbq "[.minted_after[].id] | join(\",\")")" = "#PL-3" ]'
rbfile "then everything else" '- [ ] #PL-3: minted after the path\n- [ ] #PL-4: minted in the commit that edits the path\n'
commit_at "$((DAY + 200))" "a word fixed in the path, and a task minted"
check "after the edit the compare reads zero (the re-baseline itself)" '[ "$(rbq ".minted_since")" = "0" ]'
check "and the re-baseline is reported: three open tasks the path does not name, minted at or before its edit" \
  '[ "$(rbq ".unnamed_before.count")" = "3" ] && [ "$(rbq ".unnamed_before.ids | join(\",\")")" = "#PL-2,#PL-3,#PL-4" ] && [ "$(rbq ".unnamed_before.paragraph_edited")" = "$((DAY + 200))" ]'
check "the named task is not among them" '! rbq ".unnamed_before.ids[]" | grep -qx "#PL-1"'
cd "$T"

echo "== Exit codes"
rc=0; python3 "$SCRIPT" decay >/dev/null 2>&1 || rc=$?
check "decay with no root: exit 2" '[ "$rc" -eq 2 ]'
rc=0; python3 "$SCRIPT" decay "$T/nowhere" >/dev/null 2>&1 || rc=$?
check "decay on a root with no .state: exit 2" '[ "$rc" -eq 2 ]'
check "the measure wrote nothing (git status clean)" '[ -z "$(git status --porcelain -- .state)" ]'

echo "== Status inside an order-only critical path is listed"
# Capture wrote a DONE with a date and a hash into a path opening "Order
# only:" twice in three days; the next review stripped it by hand.
mkdir -p "$T/sip/.state/workstreams/project/s" && cd "$T/sip" && git init -q -b main && git config user.email f@example.invalid && git config user.name F && git config commit.gpgsign false
printf -- '## Backlog\n**Critical path.** Order only: #QS-1 (the first) then #QS-2 (the second), DONE 2026-01-02 at abc1234; history at ws/s-2026-01-01.\n\n### Build (QS)\n- [ ] #QS-1: a task\n- [ ] #QS-2: another\n' > .state/workstreams/project/s/workstream.md
git add -A && git commit -q -m f
check "decay lists DONE, the date and the hash, and not the tag's own date" \
  '[ "$(python3 "$SCRIPT" decay "$T/sip" | jq -r "(.workstreams // .)[0].status_in_path | join(\" \")")" = "DONE 2026-01-02 abc1234" ]'
cd "$T"

echo "== A phase the path names covers that phase's open tasks"
# A review read 21 unnamed where one was: the path ordered whole phases
# by their heading code or as "the XX tasks", and every task in them
# counted as unnamed. Must-catch: a path naming #QA-1 and the QB phase,
# with open #QB-1, #QB-2 and #QC-1, reports #QC-1 alone.
for form in '#QA-1 (the first), then the build (QB), then release.' '#QA-1 (the first), then the QB tasks, then release.'; do
  command rm -rf "$T/ph"; mkdir -p "$T/ph/.state/workstreams/project/p" && cd "$T/ph" && git init -q -b main && git config user.email f@example.invalid && git config user.name F && git config commit.gpgsign false
  printf -- '## Backlog\n**Critical path.** %s It cites D12 (DX) in passing.\n\n### First (QA)\n- [ ] #QA-1: named\n\n### Build (QB)\n- [ ] #QB-1: in the phase\n- [ ] #QB-2: in the phase too\n\n### Other (QC)\n- [ ] #QC-1: nothing reaches it\n' "$form" > .state/workstreams/project/p/workstream.md
  git add -A && git commit -q -m f
  phq() { python3 "$SCRIPT" decay "$T/ph" | jq -r ".workstreams[0] | $1"; }
  check "($form) unnamed_before holds only the task nothing reaches" '[ "$(phq ".unnamed_before.ids | join(\",\")")" = "#QC-1" ] && [ "$(phq ".unnamed_before.count")" = "1" ]'
  check "($form) the phase's tasks are reported apart, the code named" '[ "$(phq ".covered_by_phase | join(\",\")")" = "#QB-1,#QB-2" ] && [ "$(phq ".phases_named | join(\",\")")" = "QB" ]'
  cd "$T"
done

echo
if [ "$RESULT" -eq 0 ]; then echo "DECAY ACCEPTANCE: ALL CHECKS PASS"; else echo "DECAY ACCEPTANCE: FAILURES ABOVE"; fi
exit "$RESULT"
