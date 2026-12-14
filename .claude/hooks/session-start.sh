#!/bin/sh
# Workstream kit session-start hook: surface ACTIVE state, the active
# workstream's detail, a roster of every workstream, the handoff inbox, and
# staleness signals. Output is bounded: a fixed preamble plus one line per
# workstream. Registered with no matcher, so it fires on every SessionStart
# event -- startup, resume, clear and compact -- and after a compaction it is
# the re-grounding: ACTIVE.md and the roster reach the model again. (Hook
# output on PreCompact and SessionEnd goes to the debug log and nowhere else,
# which is why the kit ships no nudge on those events.)
set -eu

# Normalize to absolute paths at entry.
PROJECT_DIR=${CLAUDE_PROJECT_DIR:-$(pwd)}
[ -d "$PROJECT_DIR" ] || exit 0
PROJECT_DIR=$(CDPATH= cd -- "$PROJECT_DIR" && pwd)
STATE="$PROJECT_DIR/.state"

[ -d "$STATE" ] || exit 0

NOW_S=$(date +%s)
SIZE_BYTES=65536
STALE_DAYS=14
PAUSED_DAYS=60
# Past this many bytes, Claude Code may save the hook's output to a file
# and show the session only a preview of its opening lines: outputs of
# 15.8KB and 17.3KB were each replaced by a 2KB preview that ended inside
# ACTIVE.md's Now, so a session resumed without its Next. Observed
# behaviour, not a published limit, so the flag fires well below it.
INLINE_BYTES=10240

# Dates are derived from git history, never read from a frontmatter field.
# Nothing in the kit writes such a field back, so it drifts silently and
# always UNDERSTATES -- pushing an actively-worked workstream toward a
# staleness signal it has not earned, which trains a reader to ignore this
# hook's most useful output. A derived date cannot drift because nobody
# maintains it. Falls back to mtime for a file not yet committed.
file_epoch() {
  _e=$(git -C "$PROJECT_DIR" log -1 --format=%ct -- "$1" 2>/dev/null || true)
  if [ -z "$_e" ]; then
    _e=$(date -r "$1" +%s 2>/dev/null || stat -c %Y "$1" 2>/dev/null || echo "$NOW_S")
  fi
  echo "$_e"
}

# Substantive age: the last commit that TICKED a checkbox or changed a
# DECISION heading in the file. An added OPEN line is not activity:
# capture routes each finding to a Backlog line in its owning workstream,
# and counting that line made a stale workstream read fresh with no work
# done. With neither, the age runs from the commit that created the file,
# so a new workstream that has done nothing still ages. Any commit at all is the wrong measure -- a
# whitespace-only reflow of the prose took a workstream from 15d STALE to
# 0d without changing a task, a decision or a word, and the flag then
# reported the healthy state for the file carrying the oldest unpresented
# gate. Checkbox-or-Decision is a content test on the two things the kit
# already parses, needing neither a commit convention nor a diff heuristic.
substantive_epoch() {
  _e=$(git -C "$PROJECT_DIR" log -1 --format=%ct -G'^ *- \[[xX]\] #|^### D[0-9]+' -- "$1" 2>/dev/null || true)
  [ -n "$_e" ] || _e=$(git -C "$PROJECT_DIR" log --diff-filter=A --format=%ct -- "$1" 2>/dev/null | tail -1)
  [ -n "$_e" ] || _e=$(file_epoch "$1")
  echo "$_e"
}

# Counts anchor on the task-ID form, and tolerate leading indentation so an
# indented sub-task is not silently dropped -- the rule says such lines sit at
# top level, and the counter no longer punishes the file that ignores it. This
# stops UNDER-COUNTING; it does not make a checkbox a unit of pending work.
# A bare `^- \[ \]` also matches Deletion
# Criteria, which are standing conditions rather than backlog items, so it
# overstates remaining work by however many criteria a workstream carries --
# for every workstream, permanently. The Deletion Criteria section is skipped
# for the same reason the criteria count brackets itself: a criterion whose
# text OPENS with a task ID (`- [ ] #QX-30 in project/x ...`) is a criterion
# about that task, and counting it here too read one high beside the criteria
# count. An open task appended anywhere else is still counted.
count_open()  { awk '/^## Deletion Criteria/ {f=1; next} /^## / {f=0} !f && /^ *- \[ \] #/ {n++} END {print n+0}' "$1" 2>/dev/null || true; }
count_gates() { awk '/^## Deletion Criteria/ {f=1; next} /^## / {f=0} !f && /^ *- \[ \] #G-/ {n++} END {print n+0}' "$1" 2>/dev/null || true; }

# Criteria are counted in their own section and reported SEPARATELY rather than
# folded into the task count: a satisfied-but-unticked criterion is a signal
# worth seeing, not noise to hide. A STANDING criterion -- a health condition
# that holds while the workstream lives -- is never "unmet": a checkbox cannot
# say it holds, so the count read permanently short on every never-closing
# workstream and trained the reader to skip the line. Those are reported
# apart, by the age of the oldest among their latest re-checks, and with
# a count of those breached at it (standing_summary below).
count_criteria() {
  awk '/^## Deletion Criteria/ {f=1; next} /^## / {f=0} f && /^ *- \[ \]/ && !/STANDING/ {n++} END {print n+0}' "$1"
}
# A day's epoch at its midnight. BSD date -j fills the fields a format does
# not name from the CURRENT clock, so `-f %Y-%m-%d` alone gave the day at
# the present time of day, and an age in whole days came out n or n-1 from
# run to run, by whether a second ticked between the two clock reads.
date_epoch() { date -j -f '%Y-%m-%d %H:%M:%S' "$1 00:00:00" +%s 2>/dev/null || date -d "$1" +%s 2>/dev/null || echo "$NOW_S"; }
# Every OTHER criterion line -- ticked, or open and not STANDING --
# whose newest stamp is a breach, the reading of workstream-record.py's
# deletion_criteria.failing: a ticked criterion stamped FAILS read as
# healthy, since only open STANDING lines were read.
failing_summary() {
  _f=$(awk '/^## Deletion Criteria/ {f=1; next} /^## / {f=0}
    f && (/^ *- \[[xX]\]/ || (/^ *- \[ \]/ && !/STANDING/))' "$1" | awk '
    function newest(re,   d, best) {
      best = ""
      while (match(s, re)) {
        d = substr(s, RSTART + RLENGTH - 10, 10)
        if (d > best) best = d
        s = substr(s, 1, RSTART - 1) " " substr(s, RSTART + RLENGTH)
      }
      return best
    }
    {
      D = "[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]"
      s = $0
      b = newest("(FAILS|DOES NOT HOLD|NO LONGER HOLDS) " D)
      h = newest("HOLDS " D)
      if (b != "" && b >= h) n++
    }
    END { print n + 0 }')
  [ "${_f:-0}" -gt 0 ] && printf ', %s other criteria failing at their newest stamp' "$_f"
  return 0
}
standing_summary() {
  _lines=$(awk '/^## Deletion Criteria/ {f=1; next} /^## / {f=0} f && /^ *- \[ \]/ && /STANDING/' "$1")
  [ -n "$_lines" ] || return 0
  _n=$(printf '%s\n' "$_lines" | grep -c .)
  # A line's NEWEST stamp is its latest re-check, whatever order the stamps
  # were written in (authors stamp newest-first and oldest-first alike, and
  # the textually last one scored a line re-checked today by its oldest
  # date). A stamp is `HOLDS <date>` or a breach -- `FAILS <date>`, `DOES
  # NOT HOLD <date>`, `NO LONGER HOLDS <date>` -- and a line whose newest
  # stamp is a breach, a same-day tie included, is counted breached: the
  # reading of workstream_state.standing_state. Breach forms are blanked
  # before HOLDS is read, so `NO LONGER HOLDS` is not also read as a hold.
  # A line whose newest stamp is `UNESTABLISHED <date>` has never held: it
  # is counted apart and kept out of the age and the breaches, the reading
  # of workstream_state.standing_unestablished.
  # Prints "<never> <breached> <unestablished> <oldest latest re-check>".
  _stats=$(printf '%s\n' "$_lines" | awk '
    function newest(re,   d, best) {
      best = ""
      while (match(s, re)) {
        d = substr(s, RSTART + RLENGTH - 10, 10)
        if (d > best) best = d
        s = substr(s, 1, RSTART - 1) " " substr(s, RSTART + RLENGTH)
      }
      return best
    }
    {
      D = "[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]"
      s = $0
      u = newest("UNESTABLISHED " D)
      b = newest("(FAILS|DOES NOT HOLD|NO LONGER HOLDS) " D)
      h = newest("HOLDS " D)
      latest = (h > b) ? h : b
      if (u != "" && u >= latest) { unest++; next }
      if (latest == "") { never++; next }
      if (oldest == "" || latest < oldest) oldest = latest
      if (b != "" && b >= h) breached++
    }
    END { printf "%d %d %d %s\n", never, breached, unest, oldest }')
  set -- $_stats
  _never=$1; _breached=$2; _unest=$3; _oldest=${4:-}
  _b=''
  [ "$_breached" -gt 0 ] && _b=", $_breached breached at the last re-check"
  _u=''
  [ "$_unest" -gt 0 ] && _u="$_unest not yet established, which the backlog makes true"
  if [ "$_never" -gt 0 ]; then
    printf ', standing: %s (%s never re-checked%s%s)' "$_n" "$_never" "$_b" "${_u:+, $_u}"
  elif [ -n "$_oldest" ]; then
    printf ', standing: %s (oldest re-check %sd ago%s%s)' "$_n" "$(( (NOW_S - $(date_epoch "$_oldest")) / 86400 ))" "$_b" "${_u:+, $_u}"
  else
    printf ', standing: %s (%s)' "$_n" "$_u"
  fi
}

# A gate decided in the record and never presented carries the DATED marker
# the rule names -- SATISFIED <date>, READY <date>, or "criterion is met
# <date>" -- somewhere in its BLOCK, the gate line plus every continuation
# under it, since a gate accretes agenda and wraps. The date is what tells a
# marking from a mention: a build note quoting "the SATISFIED sentence"
# fired this flag on the kit's own gate, and a marker on the fourth line of a
# fourteen-line gate was invisible to a first-line grep for weeks. Same
# predicate as the record script's `satisfied_text`, written twice because
# this is shell; the leading class is awk's word boundary, so UNSATISFIED
# and NOTREADY do not fire. Prints 1 or 0.
gate_ready() {
  awk '
    function check() { if (blk ~ /(^|[^A-Za-z0-9_])(SATISFIED|READY|criterion is met) [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/) found = 1 }
    /^ *- \[ \] #G-/ { if (ingate) check(); blk = $0; ingate = 1; next }
    ingate && (/^ *$/ || /^#/ || /^ *- /) { check(); ingate = 0; blk = ""; next }
    ingate { blk = blk " " $0; next }
    END { if (ingate) check(); print found + 0 }
  ' "$1"
}

# The frontmatter and the Purpose section -- where a paused workstream
# says what resumes it, and the only text the NO-RESUME check reads. HTML
# comments are dropped: the create template's guidance under the Purpose
# placeholder says "what resumes it", so a paused workstream that kept the
# comment was never flagged.
head_through_purpose() {
  awk '
    function strip(s,   a, b) {
      while ((a = index(s, "<!--")) > 0) {
        b = index(substr(s, a + 4), "-->")
        if (b == 0) { inc = 1; return substr(s, 1, a - 1) }
        s = substr(s, 1, a - 1) substr(s, a + 4 + b + 2)
      }
      return s
    }
    /^## / && $0 !~ /^## Purpose/ {exit}
    inc { e = index($0, "-->"); if (e == 0) next; $0 = substr($0, e + 3); inc = 0 }
    { print strip($0) }' "$1"
}

file_kb() { echo $(( $(wc -c < "$1" | tr -d ' ') / 1024 )); }
file_bytes() { wc -c < "$1" | tr -d ' '; }
age_days() { echo $(( (NOW_S - $(substantive_epoch "$1")) / 86400 )); }
frontmatter_value() { grep "^$2:" "$1" 2>/dev/null | head -1 | cut -d' ' -f2 || true; }

# A size the user has decided to leave -- `size_ack: <YYYY-MM-DD>` in the
# frontmatter -- is not a drain owed: SIZE stays quiet for 30 days from
# the date, or until the file grows a quarter past its size at the last
# commit on or before it (its current size when there is none). Nine of
# one project's twenty workstreams carried the flag, each decided.
# `workstream-record.py fires` reads it the same way.
SIZE_ACK_DAYS=30
size_acked() { # <file> <bytes>: exit 0 while an acknowledgement holds
  _d=$(awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit }
            /^size_ack: *[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { sub(/^size_ack: */, ""); print substr($0, 1, 10); exit }' "$1" 2>/dev/null || true)
  [ -n "$_d" ] || return 1
  _age=$(( (NOW_S - $(date_epoch "$_d")) / 86400 ))
  [ "$_age" -ge 0 ] && [ "$_age" -le "$SIZE_ACK_DAYS" ] || return 1
  _c=$(git -C "$PROJECT_DIR" log -1 --format=%H --before="$_d 23:59:59" -- "$1" 2>/dev/null || true)
  _rel=${1#"$PROJECT_DIR"/}
  _at=$([ -n "$_c" ] && git -C "$PROJECT_DIR" cat-file -s "$_c:$_rel" 2>/dev/null || echo "$2")
  [ "$2" -le $(( _at + _at / 4 )) ]
}

# The output is gathered, measured, and printed whole at exit, with an
# OUTPUT line FIRST when it is past INLINE_BYTES: a line at the end is the
# part a preview drops. Printed from an EXIT trap, so an early exit or a
# failure under set -e still prints what was gathered.
HOOK_OUT=$(mktemp "${TMPDIR:-/tmp}/ws-session-start.XXXXXX" 2>/dev/null || true)
flush_output() {
  exec 1>&3 3>&-
  n=$(wc -c < "$HOOK_OUT" | tr -d ' ')
  if [ "$n" -gt "$INLINE_BYTES" ]; then
    echo "OUTPUT: this print is $((n / 1024))KB, past the ${INLINE_BYTES}-byte point where Claude Code may show only a preview of its opening lines -- ACTIVE.md's pointer and Next print first; shorten ACTIVE.md with /workstream-capture (Now, Next and Blockers to the present state)."
  fi
  cat "$HOOK_OUT"
  rm -f "$HOOK_OUT"
}
if [ -n "$HOOK_OUT" ]; then
  exec 3>&1 1>"$HOOK_OUT"
  trap flush_output EXIT
fi

echo "--- Workstreams ---"

# Which checkout was read, when the repository has more than one. Claude
# Code resumes a session in the worktree it last worked in but runs this
# hook in the launch directory first, and nothing the hook is given names
# the worktree: CLAUDE_PROJECT_DIR, the working directory and the hook
# input's cwd all name the launch directory on a resume (measured with a
# session that entered a worktree and was resumed from the main checkout).
# So a resumed session was shown the main checkout's ACTIVE.md while its
# branch was many tasks further on. The hook cannot know where the session
# will work; it says which checkout it read and lists every other worktree
# whose branch carries .state/ commits this checkout lacks, which is the
# signal that the state shown is not the newest.
WT_PORC=$(git -C "$PROJECT_DIR" worktree list --porcelain 2>/dev/null || true)
WT_N=$(printf '%s\n' "$WT_PORC" | grep -c '^worktree ' || true)
if [ "${WT_N:-0}" -gt 1 ]; then
  HERE_REAL=$(CDPATH= cd -- "$PROJECT_DIR" && pwd -P)
  HERE_BRANCH=$(git -C "$PROJECT_DIR" rev-parse --abbrev-ref HEAD 2>/dev/null || echo '?')
  echo "Checkout read: $PROJECT_DIR ($HERE_BRANCH), one of $WT_N worktrees of this repository."
  TAB=$(printf '\t')
  printf '%s\n' "$WT_PORC" | awk '
    /^worktree / { p = substr($0, 10); h = ""; b = "(detached)" }
    /^HEAD /     { h = $2 }
    /^branch /   { b = $2; sub(/^refs\/heads\//, "", b) }
    /^$/         { if (p != "") print p "\t" h "\t" b; p = "" }
    END          { if (p != "") print p "\t" h "\t" b }' |
  while IFS="$TAB" read -r wt_path wt_head wt_branch; do
    [ -d "$wt_path" ] || continue
    [ "$(CDPATH= cd -- "$wt_path" && pwd -P)" = "$HERE_REAL" ] && continue
    wt_n=$(git -C "$PROJECT_DIR" rev-list --count "HEAD..$wt_head" -- .state 2>/dev/null || echo 0)
    [ "${wt_n:-0}" -gt 0 ] || continue
    echo "  NEWER STATE: $wt_path ($wt_branch) has $wt_n commit(s) changing .state/ that this checkout lacks -- if the session works there, read its own .state/ACTIVE.md, not the one below."
  done
fi

# ACTIVE.md: print whole file (kept short by convention), its frontmatter
# and its `## Next` section FIRST, then the rest in file order: a preview
# of the opening lines must still carry the pointer and the resume target.
if [ -f "$STATE/ACTIVE.md" ]; then
  awk '
    NR == 1 && /^---[ \t]*$/ { fm = 1; print; next }
    fm == 1 { print; if (/^---[ \t]*$/) fm = 2; next }
    { line[++n] = $0 }
    END {
      for (i = 1; i <= n; i++) if (line[i] ~ /^## Next[ \t]*$/) { s = i; break }
      if (!s) { for (i = 1; i <= n; i++) print line[i]; exit }
      for (e = s + 1; e <= n && line[e] !~ /^## /; e++) ;
      for (i = s; i < e; i++) print line[i]
      for (i = 1; i < s; i++) print line[i]
      for (i = e; i <= n; i++) print line[i]
    }' "$STATE/ACTIVE.md"
else
  echo "No ACTIVE.md; run /workstream-create or the kit installer."
fi

# Active workstream detail + staleness.
WS=$(grep '^workstream:' "$STATE/ACTIVE.md" 2>/dev/null | head -1 | cut -d' ' -f2- || true)
if [ -n "${WS:-}" ] && [ "$WS" != "none" ]; then
  WS_FILE="$STATE/workstreams/$WS/workstream.md"
  if [ -f "$WS_FILE" ]; then
    OPEN=$(count_open "$WS_FILE")
    GATES=$(count_gates "$WS_FILE")
    CRIT=$(count_criteria "$WS_FILE")
    STATUS=$(frontmatter_value "$WS_FILE" status)
    echo "Active workstream: $WS (status: $STATUS, open tasks: $OPEN, open gates: $GATES, unmet criteria: $CRIT$(standing_summary "$WS_FILE")$(failing_summary "$WS_FILE"))"

    # Size: a completion note is one line however long it runs, so line count
    # understates reading cost. Warn on bytes, well before a single read fails.
    WS_BYTES=$(file_bytes "$WS_FILE")
    if [ "$WS_BYTES" -gt "$SIZE_BYTES" ] && ! size_acked "$WS_FILE" "$WS_BYTES"; then
      # A CLOSING workstream -- not `maintain`, its Completion (CL) phase open,
      # and nothing else open or every non-STANDING criterion met -- carries its size
      # to the closure tag: a drain first thins the record the tag keeps.
      # The same reading as `workstream-record.py record`'s `closing`.
      CL_OPEN=$(awk '/^## Backlog/ {b=1; next} /^## / {b=0} b && /^### / {cl = ($0 ~ /\(([A-Z0-9]+ *\/ *)*CL( *\/ *[A-Z0-9]+)*\)/)} b && cl && /^ *- \[ \] #/ {n++} END {print n+0}' "$WS_FILE")
      CRIT_DONE=$(awk '/^## Deletion Criteria/ {f=1; next} /^## / {f=0} f && /^ *- \[[xX]\]/ && !/STANDING/ {n++} END {print n+0}' "$WS_FILE")
      WS_TYPE=$(frontmatter_value "$WS_FILE" type)
      if [ "$WS_TYPE" != maintain ] && [ "$CL_OPEN" -gt 0 ] && { [ "$OPEN" -eq "$CL_OPEN" ] || { [ "$CRIT" -eq 0 ] && [ "$CRIT_DONE" -gt 0 ]; }; }; then
        echo "SIZE: workstream.md is $((WS_BYTES / 1024))KB -- past comfortable single-read size, and the workstream is closing. Carry the size to its closure tag with /workstream-close; do not drain first, since the tag keeps the full record."
      else
        echo "SIZE: workstream.md is $((WS_BYTES / 1024))KB -- past comfortable single-read size. Drain it with /workstream-extract (its Move 3b rotation once it outgrows draining, closing or not), split the workstream (/workstream-review) if what grew is live scope, or leave it with \`size_ack: <date>\` in the frontmatter if the user decides to."
      fi
    fi

    # Staleness: ACTIVE.md last changed well before the repo's last commit
    # (work happening outside the workstream), or workstream.md's checkboxes
    # and Decisions untouched -- for an active workstream; a paused one is
    # judged below by whether its pause names a resume trigger.
    ACT_S=$(file_epoch "$STATE/ACTIVE.md")
    LAST_COMMIT_S=$(git -C "$PROJECT_DIR" log -1 --format=%ct 2>/dev/null || true)
    [ -n "$LAST_COMMIT_S" ] || LAST_COMMIT_S=$NOW_S
    LAG_D=$(( (LAST_COMMIT_S - ACT_S) / 86400 ))
    # Days alone miss a short, dense gap: a five-day sitting committed four
    # workstream changes after ACTIVE.md last moved, and the next session got
    # no signal because five is under seven. So the lag is also counted in
    # COMMITS that changed a workstream file since ACTIVE.md's own last
    # commit; one such commit is ordinary (a capture that also updates the
    # pointer lands as two), two is where a census of 35 consumers found the
    # pointer genuinely behind. Silent while ACTIVE.md has no commit.
    ACT_SHA=$(git -C "$PROJECT_DIR" log -1 --format=%H -- "$STATE/ACTIVE.md" 2>/dev/null || true)
    WS_LAG_N=0
    if [ -n "$ACT_SHA" ]; then
      WS_LAG_N=$(git -C "$PROJECT_DIR" rev-list --count "${ACT_SHA}..HEAD" -- "$STATE/workstreams" 2>/dev/null || echo 0)
    fi
    if [ "$LAG_D" -gt 7 ]; then
      echo "STALENESS: ACTIVE.md last changed ${LAG_D}d before the repo's last commit -- work may be happening outside the workstream. Reconcile before new task work."
    elif [ "$WS_LAG_N" -ge 2 ]; then
      echo "STALENESS: $WS_LAG_N commits changed workstream files since ACTIVE.md last changed -- its Now and Next may describe an earlier session. Reconcile before new task work."
    fi
    AGE_D=$(age_days "$WS_FILE")
    if [ "$STATUS" != "paused" ] && [ "$AGE_D" -gt "$STALE_DAYS" ]; then
      echo "STALENESS: no checkbox ticked or Decision changed in ${AGE_D}d. Reconcile: update, pause, or close."
    fi
  else
    echo "WARNING: ACTIVE.md points at $WS but $WS_FILE is missing."
  fi
fi

# Uncommitted TRACKED changes, one bounded line: a session that ended as the
# user's last answer arrived left decisions written and uncommitted, and the
# next session read a record that did not hold them. Untracked files are
# left out on purpose -- a census found them in a third of consumer trees for
# ordinary reasons (media, drafts, logs), where tracked edits sat in under a
# tenth -- since a line that fires that often trains its reader to skip it.
# State files are named first; at most five names print.
DIRTY=$(git -C "$PROJECT_DIR" diff --name-only HEAD -- 2>/dev/null || true)
if [ -n "$DIRTY" ]; then
  DIRTY_N=$(printf '%s\n' "$DIRTY" | grep -c .)
  DIRTY_SORTED=$( { printf '%s\n' "$DIRTY" | grep '^\.state/' || true; printf '%s\n' "$DIRTY" | grep -v '^\.state/' || true; } )
  DIRTY_SHOWN=$(printf '%s\n' "$DIRTY_SORTED" | head -5 | awk 'NR > 1 { printf ", " } { printf "%s", $0 }')
  DIRTY_MORE=''
  [ "$DIRTY_N" -gt 5 ] && DIRTY_MORE=" and $((DIRTY_N - 5)) more"
  echo "UNCOMMITTED: $DIRTY_N tracked file(s) changed and not committed: $DIRTY_SHOWN$DIRTY_MORE. A session may have ended before committing; read \`git status\` before trusting the record."
fi

# Roster: EVERY workstream, not only the one ACTIVE.md points at. The pointer
# names what a session is working, not what is open, so gating this on it hid
# every unpointed workstream -- including the accreting and abandoned ones the
# SIZE and STALE signals exist to surface.
WS_COUNT=0
for f in "$STATE"/workstreams/*/*/workstream.md; do
  [ -f "$f" ] || continue
  WS_COUNT=$((WS_COUNT + 1))
done

# The archive ledger, for the ghost check: a name the ledger records as
# closed and a directory that is still present are the two halves of a
# closure that did not finish, and nothing else compares them. A
# half-closed workstream sat fifteen days counted as live that way.
LEDGER="$STATE/workstreams/ARCHIVE.md"

if [ "$WS_COUNT" -gt 0 ]; then
  echo "Workstreams ($WS_COUNT) -- '->' marks the active pointer:"
  FLAGGED=0
  for f in "$STATE"/workstreams/*/*/workstream.md; do
    [ -f "$f" ] || continue
    WS_DIR=${f%/workstream.md}
    WS_ID="$(basename "$(dirname "$WS_DIR")")/$(basename "$WS_DIR")"
    R_STATUS=$(frontmatter_value "$f" status)
    R_TYPE=$(frontmatter_value "$f" type)
    [ -n "$R_TYPE" ] || R_TYPE=$(basename "$(dirname "$WS_DIR")")
    R_OPEN=$(count_open "$f")
    R_GATES=$(count_gates "$f")
    R_KB=$(file_kb "$f")
    R_AGE=$(age_days "$f")
    R_MARK="  "
    if [ "$WS_ID" = "${WS:-}" ]; then R_MARK="->"; fi
    R_FLAGS=""
    R_BYTES=$(file_bytes "$f")
    if [ "$R_BYTES" -gt "$SIZE_BYTES" ]; then
      if size_acked "$f" "$R_BYTES"; then R_FLAGS="$R_FLAGS SIZE-ACK"; else R_FLAGS="$R_FLAGS SIZE"; fi
      FLAGGED=1
    fi
    if [ "$R_STATUS" = "paused" ]; then
      # A paused row is not stale for being old -- the legend's remedy would
      # tell it to pause. Its question is whether the pause names what
      # resumes it; one that does not is a wish, and the longer threshold
      # gives it a date. Only the frontmatter and the Purpose are read: a
      # whole-file match let a Learning that mentioned resuming, or a
      # Purpose saying "session resume", suppress the flag for good.
      if [ "$R_AGE" -gt "$PAUSED_DAYS" ] && ! head_through_purpose "$f" 2>/dev/null | grep -qiE 'resum(e|es|ed|ing)|unpause|re-?open'; then
        R_FLAGS="$R_FLAGS NO-RESUME"; FLAGGED=1
      fi
    elif [ "$R_AGE" -gt "$STALE_DAYS" ]; then
      R_FLAGS="$R_FLAGS STALE"; FLAGGED=1
    fi
    if [ "$R_STATUS" = "done" ] || { [ -f "$LEDGER" ] && grep -qE "^- [0-9]{4}-[0-9]{2}-[0-9]{2} $WS_ID( |$)" "$LEDGER" 2>/dev/null; }; then
      R_FLAGS="$R_FLAGS GHOST"; FLAGGED=1
    fi
    if [ "$(gate_ready "$f")" = "1" ]; then R_FLAGS="$R_FLAGS GATE-READY"; FLAGGED=1; fi
    printf '%s %-36s %-8s %-7s %3s open %2s gate %5sKB %4sd%s\n' \
      "$R_MARK" "$WS_ID" "$R_TYPE" "$R_STATUS" "$R_OPEN" "$R_GATES" "$R_KB" "$R_AGE" "$R_FLAGS"
  done
  if [ "$FLAGGED" -eq 1 ]; then
    echo "SIZE = past single-read size, drain with /workstream-extract. SIZE-ACK = a size the user decided to leave (size_ack), quiet for ${SIZE_ACK_DAYS}d or until it grows a quarter. STALE = no checkbox ticked or Decision changed in ${STALE_DAYS}d+, update/pause/close. NO-RESUME = paused ${PAUSED_DAYS}d+ whose frontmatter and Purpose name no resume trigger; name one there or close. GHOST = in the archive ledger or marked done yet still present; finish the closure. GATE-READY = an open gate records its exit criterion met (dated marker); present it."
  fi
fi

# The drain's symptoms, one line per workstream that fires, from the
# record script's `fires` sub-command -- undispositioned Learnings, a
# completed phase, size, a notes.md, a stray file, a STANDING criterion
# unchecked past the interval -- and, not a drain, open tasks whose block
# names a future date after before or by, nearest first, since a hard
# date sits on neither the critical path nor Next unless someone reads
# every open line. The hook is what every session reads
# unasked, so this is where accumulation gets a trigger; python stays
# optional, and without it the roster above (SIZE, the floor) is what
# prints. The script is found beside this hook, never by a guess.
RECORD_PY="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)/scripts/workstream-record.py"
if command -v python3 >/dev/null 2>&1 && [ -f "$RECORD_PY" ]; then
  FIRES=$(python3 "$RECORD_PY" fires "$PROJECT_DIR" 2>/dev/null | grep -v ': quiet$' || true)
  if [ -n "$FIRES" ]; then
    echo "Drain (workstream-record.py fires -- run /workstream-extract on what fires; an open task dated ahead is no drain: bring it into ACTIVE.md's Next before its date):"
    printf '%s\n' "$FIRES" | sed 's/^/  /'
  fi
  # Bare ID mentions in live prose, one line per file that has any: the
  # rule's gloss convention as a check. Not a drain symptom -- extract
  # does not gloss -- so it prints under its own heading; the fix is a
  # pass over the named file (a review, or the capture that next writes
  # it).
  BARE=$(python3 "$RECORD_PY" bare-ids "$PROJECT_DIR" --text 2>/dev/null || true)
  if [ -n "$BARE" ]; then
    echo "Gloss (workstream-record.py bare-ids -- an id outside its backlog line carries a few words, \`#QX-37 (the phase split question)\`):"
    printf '%s\n' "$BARE" | sed 's/^/  /'
  fi
fi

# Handoff inbox count + oldest age. The directory is NAMED: a project whose
# deletion criteria spoke of a different inbox read "inbox is empty" as
# true for eleven days while a real handoff sat untriaged elsewhere. A
# handoff is aged by its frontmatter `date:`, the day it was filed, and by
# file mtime only when it carries none: mtime is reset by a fresh clone and
# by a stash and pop, and an upgrade's stash re-wrote three uncommitted
# handoffs as new, reporting 17 days for one filed 78 days before.
handoff_date() {
  awk 'NR == 1 && $0 != "---" { exit } NR > 1 && $0 == "---" { exit }
       NR > 1 && /^date: *[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]/ { sub(/^date: */, ""); print substr($0, 1, 10); exit }' "$1" 2>/dev/null || true
}
# A handoff that arrived uncommitted leaves no record once triage deletes
# it, so the receive's first step files it; receivers skipped that step
# for three of five replies, each surviving only as its receive commit's
# prose. The hook names every untracked arrival, so the step is in front
# of the session before triage begins.
HCOUNT=0
OLDEST_D=0
UNFILED=""
UNFILED_N=0
IN_GIT=0
git -C "$PROJECT_DIR" rev-parse --git-dir >/dev/null 2>&1 && IN_GIT=1
for f in "$STATE/handoffs"/*.md; do
  [ -f "$f" ] || continue
  HCOUNT=$((HCOUNT + 1))
  if [ "$IN_GIT" -eq 1 ] && ! git -C "$PROJECT_DIR" ls-files --error-unmatch -- "$f" >/dev/null 2>&1; then
    UNFILED_N=$((UNFILED_N + 1))
    [ "$UNFILED_N" -le 3 ] && UNFILED="$UNFILED${UNFILED:+, }$(basename "$f")"
  fi
  F_S=""
  F_DATE=$(handoff_date "$f")
  if [ -n "$F_DATE" ]; then
    F_S=$(date -j -f '%Y-%m-%d %H:%M:%S' "$F_DATE 00:00:00" +%s 2>/dev/null || date -d "$F_DATE" +%s 2>/dev/null || true)
  fi
  [ -n "$F_S" ] || F_S=$(date -r "$f" +%s 2>/dev/null || stat -c %Y "$f" 2>/dev/null || echo "$NOW_S")
  D=$(( (NOW_S - F_S) / 86400 ))
  [ "$D" -gt "$OLDEST_D" ] && OLDEST_D=$D || true
done
if [ "$HCOUNT" -gt 0 ]; then
  echo "Handoffs pending in .state/handoffs/: $HCOUNT (oldest: ${OLDEST_D}d). Triage with /handoff before new task work if aging."
  if [ "$UNFILED_N" -gt 0 ]; then
    MORE=""
    [ "$UNFILED_N" -gt 3 ] && MORE=" and $((UNFILED_N - 3)) more"
    echo "  UNCOMMITTED: $UNFILED_N arrived without a filing commit ($UNFILED$MORE); commit each as a filing before triage, since a deletion of an untracked file leaves no record."
  fi
fi

# A tracked executable that is not executable on disk: the mode bit lost
# to a permission-dropping copy or sync, content untouched. Anything run
# by path fails with exit 126 -- before 0.11.2 that included both kit
# hooks, so this one never ran to say so and a checkout 31 commits behind
# went unreported. Registered through `sh`, the hook runs regardless and
# names what lost the bit. Silent outside a git repository.
MODE_LOST=$(git -C "$PROJECT_DIR" ls-files -s 2>/dev/null \
  | awk '$1 == "100755" { sub(/^[^\t]*\t/, ""); print }' \
  | while IFS= read -r p; do
      if [ -e "$PROJECT_DIR/$p" ] && [ ! -x "$PROJECT_DIR/$p" ]; then printf '%s\n' "$p"; fi
    done || true)
if [ -n "$MODE_LOST" ]; then
  MODE_N=$(printf '%s\n' "$MODE_LOST" | grep -c .)
  echo "MODE: $MODE_N tracked executable(s) are not executable on disk (first: $(printf '%s\n' "$MODE_LOST" | head -1)). Anything run by path fails with exit 126; restore with \`git checkout -- <path>\` or chmod +x, then check \`git status -sb\` for a checkout left behind."
fi

# Versions compared as numbers, field by field: lt, eq, gt, or unknown for
# a form that is not dotted digits. A string comparison cannot order
# 0.11.10 after 0.11.9, and an inequality alone cannot say which side is
# behind.
version_cmp() {
  awk -v a="$1" -v b="$2" 'BEGIN {
    if (a !~ /^[0-9]+(\.[0-9]+)*$/ || b !~ /^[0-9]+(\.[0-9]+)*$/) { print "unknown"; exit }
    na = split(a, x, "."); nb = split(b, y, "."); n = (na > nb) ? na : nb
    for (i = 1; i <= n; i++) {
      p = (i <= na) ? x[i] + 0 : 0; q = (i <= nb) ? y[i] + 0 : 0
      if (p < q) { print "lt"; exit }
      if (p > q) { print "gt"; exit }
    }
    print "eq" }'
}

# Installed kit version against the kit checkout's VERSION. The checkout
# is located by WORKSTREAM_KIT_DIR alone, which install.sh records in the
# consumer's untracked settings.local.json env as the path it ran from, or
# the one its --record-kit-dir names -- so the hook
# carries no layout convention of its own (an earlier version guessed two
# fleet-specific worktree layouts under $HOME, a private convention in a
# public hook). One external fact every kit-using project shares,
# surfaced to every reader; SILENT where the variable is unset or names
# no checkout, since a guess would read as a fact.
INSTALLED=$(head -1 "$PROJECT_DIR/.claude/workstream-kit.version" 2>/dev/null | tr -d ' ' || true)
if [ -n "$INSTALLED" ]; then
  KIT_VERSION_FILE=""
  if [ -n "${WORKSTREAM_KIT_DIR:-}" ] && [ -f "${WORKSTREAM_KIT_DIR}/VERSION" ]; then
    KIT_VERSION_FILE="${WORKSTREAM_KIT_DIR}/VERSION"
  fi
  if [ -n "$KIT_VERSION_FILE" ]; then
    AVAILABLE=$(head -1 "$KIT_VERSION_FILE" | tr -d ' ')
    # Equal VERSIONs do not mean equal content: a checkout carrying
    # commits past the installed source at the same VERSION is a build
    # not yet tagged, and "matches" would be a false statement at every
    # session start of the project building it. The .source stamp names
    # the installed commit; where the checkout resolves it, the count of
    # commits past it is what is reported.
    KIT_DIR=${KIT_VERSION_FILE%/VERSION}
    SOURCE=$(sed -n 's/^source: //p' "$PROJECT_DIR/.claude/workstream-kit.source" 2>/dev/null | head -1 | tr -d ' ')
    # The installed source has to be an ANCESTOR of the checkout's tip
    # before commits past it mean anything: after a re-cut the old
    # release commit is gone from history (or reachable only through a
    # backup tag), and both earlier branches misread that -- an
    # unresolvable source fell through to "matches", a tag-reachable one
    # counted the re-cut's commits as "an unreleased build".
    AHEAD=""
    ANCESTOR=""
    if [ -n "$SOURCE" ]; then
      if git -C "$KIT_DIR" merge-base --is-ancestor "$SOURCE" HEAD >/dev/null 2>&1; then
        ANCESTOR=yes
        AHEAD=$(git -C "$KIT_DIR" rev-list --count "${SOURCE}..HEAD" 2>/dev/null || true)
      else
        ANCESTOR=no
      fi
    fi
    # The CHECKOUT can be the one behind: a project upgraded on one machine
    # and pulled on another whose kit checkout was not. Ancestry decides
    # where the installed source resolves here (the checkout's tip is an
    # ancestor of it); where it does not, the versions compared as numbers
    # do. Reading any inequality as "upgrade" sent such a project to an
    # install that would downgrade it. The source has to sit on a branch,
    # local or remote-tracking: a commit kept only by a backup tag is a
    # re-cut's leftover, not a release this checkout has yet to pull.
    BEHIND=""
    if [ "$ANCESTOR" = no ] && git -C "$KIT_DIR" merge-base --is-ancestor HEAD "$SOURCE" >/dev/null 2>&1 &&
       [ -n "$(git -C "$KIT_DIR" for-each-ref --contains "$SOURCE" --format='%(refname)' refs/heads refs/remotes 2>/dev/null)" ]; then
      BEHIND=$(git -C "$KIT_DIR" rev-list --count "HEAD..$SOURCE" 2>/dev/null || echo '?')" commit(s)"
    elif [ "$ANCESTOR" != yes ] && [ "$(version_cmp "$INSTALLED" "$AVAILABLE")" = gt ]; then
      BEHIND="version"
    fi
    if [ -n "$BEHIND" ]; then
      echo "Kit: $INSTALLED installed, but the kit checkout is BEHIND it (has $AVAILABLE${SOURCE:+, installed source $SOURCE}) -- pull the kit checkout ($KIT_DIR); /workstream-upgrade from it now would downgrade this project."
    elif [ "$AVAILABLE" != "$INSTALLED" ]; then
      echo "Kit: $INSTALLED installed, kit checkout has $AVAILABLE -- upgrade with /workstream-upgrade (re-runs install.sh from the kit checkout; README, Upgrading)."
    elif [ "$ANCESTOR" = no ]; then
      echo "Kit: $INSTALLED installed from $SOURCE, which is not in this kit checkout's history (a re-cut, or another checkout) -- re-install with /workstream-upgrade."
    elif [ -n "$AHEAD" ] && [ "$AHEAD" -gt 0 ]; then
      echo "Kit: $INSTALLED installed from $SOURCE; the kit checkout is $AHEAD commit(s) past it at the same VERSION -- an unreleased build, not a match."
    else
      echo "Kit: $INSTALLED installed, matches the kit checkout."
    fi
  fi
fi

exit 0
